import Darwin
import Foundation
import IOKit.ps
import Network

enum NetworkState: Equatable {
    case hotspot
    case wifi
    case ethernet
    case offline
    case unknown
}

@MainActor
final class SystemMonitor: ObservableObject {
    @Published private(set) var networkState: NetworkState = .unknown
    @Published private(set) var batteryPercentage: Int?
    @Published private(set) var isPluggedIn: Bool = false

    private let pathMonitor = NWPathMonitor()
    private let monitorQueue = DispatchQueue(label: "com.lidawake.network", qos: .utility)

    init() {
        startNetworkMonitor()
        refreshBattery()
    }

    deinit {
        pathMonitor.cancel()
    }

    func refreshBattery() {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef]
        else {
            batteryPercentage = nil
            isPluggedIn = false
            return
        }

        for source in sources {
            guard let info = IOPSGetPowerSourceDescription(snapshot, source)?.takeUnretainedValue() as? [String: Any],
                  let type = info[kIOPSTypeKey as String] as? String,
                  type == kIOPSInternalBatteryType as String
            else {
                continue
            }

            let current = info[kIOPSCurrentCapacityKey as String] as? Int
            let maxCap = info[kIOPSMaxCapacityKey as String] as? Int
            if let current, let maxCap, maxCap > 0 {
                batteryPercentage = Int((Double(current) / Double(maxCap) * 100.0).rounded())
            } else {
                batteryPercentage = current
            }

            let powerState = info[kIOPSPowerSourceStateKey as String] as? String
            isPluggedIn = (powerState == kIOPSACPowerValue as String)
            return
        }

        batteryPercentage = nil
        isPluggedIn = false
    }

    private func startNetworkMonitor() {
        pathMonitor.pathUpdateHandler = { [weak self] path in
            let nextState = Self.classify(path: path)
            Task { @MainActor [weak self] in
                self?.networkState = nextState
            }
        }
        pathMonitor.start(queue: monitorQueue)
    }

    private nonisolated static func classify(path: NWPath) -> NetworkState {
        guard path.status == .satisfied else {
            return .offline
        }
        if path.isExpensive || hasIPhoneHotspotSubnet() {
            return .hotspot
        }
        if path.usesInterfaceType(.wiredEthernet) && !path.usesInterfaceType(.wifi) {
            return .ethernet
        }
        if path.usesInterfaceType(.wifi) {
            return .wifi
        }
        if path.usesInterfaceType(.cellular) {
            return .hotspot
        }
        return .wifi
    }

    /// Zero-permission fallback: Apple iPhone Personal Hotspot assigns 172.20.10.x on the active interface.
    private nonisolated static func hasIPhoneHotspotSubnet() -> Bool {
        var ifaddrPointer: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddrPointer) == 0, let firstAddr = ifaddrPointer else {
            return false
        }
        defer { freeifaddrs(ifaddrPointer) }

        var cursor: UnsafeMutablePointer<ifaddrs>? = firstAddr
        while let addr = cursor {
            defer { cursor = addr.pointee.ifa_next }

            let flags = Int32(addr.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0
            let isRunning = (flags & IFF_RUNNING) != 0
            let isLoopback = (flags & IFF_LOOPBACK) != 0
            guard isUp, isRunning, !isLoopback, let sa = addr.pointee.ifa_addr else {
                continue
            }
            guard sa.pointee.sa_family == UInt8(AF_INET) else {
                continue
            }

            var hostBuffer = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            let result = getnameinfo(
                sa,
                socklen_t(sa.pointee.sa_len),
                &hostBuffer,
                socklen_t(hostBuffer.count),
                nil,
                0,
                NI_NUMERICHOST
            )
            if result == 0 {
                let ip = String(cString: hostBuffer)
                if ip.hasPrefix("172.20.10.") {
                    return true
                }
            }
        }
        return false
    }
}
