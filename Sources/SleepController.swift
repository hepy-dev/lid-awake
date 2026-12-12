import AppKit
import Foundation
import ServiceManagement

@MainActor
final class SleepController: ObservableObject {
    @Published private(set) var sleepDisabled: Bool = false
    @Published private(set) var isToggling: Bool = false
    @Published private(set) var needsSudoSetup: Bool = false
    @Published private(set) var errorMessage: String?
    @Published var launchAtLogin: Bool = false

    var onStateChange: ((Bool) -> Void)?

    static var sudoSetupCommand: String {
        if let scriptPath = Bundle.main.path(forResource: "setup-sudoers", ofType: "sh") {
            let escaped = scriptPath.replacingOccurrences(of: "'", with: "'\\''")
            return "sudo '\(escaped)'"
        }
        return "sudo ./scripts/setup-sudoers.sh"
    }
    private static let launchAgentLabel = "com.lidawake.app"

    private var pollTimer: Timer?
    private var wakeObserver: NSObjectProtocol?

    init() {
        launchAtLogin = Self.readLaunchAtLoginState()
        refreshStatus()
        startPolling()
        observeSystemWake()
    }

    deinit {
        pollTimer?.invalidate()
        if let wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver)
        }
    }

    func refreshStatus() {
        Task.detached(priority: .utility) {
            let result = Self.runProcess(executable: "/usr/bin/pmset", arguments: ["-g"])
            guard result.exitCode == 0 else { return }
            guard let parsed = Self.parseSleepDisabled(from: result.stdout) else { return }

            await MainActor.run { [weak self] in
                guard let self else { return }
                let changed = self.sleepDisabled != parsed
                self.sleepDisabled = parsed
                if changed {
                    self.onStateChange?(parsed)
                }
            }
        }
    }

    func setSleepDisabled(_ target: Bool) {
        guard !isToggling else { return }
        if target == sleepDisabled && !needsSudoSetup && errorMessage == nil {
            return
        }

        isToggling = true
        let flag = target ? "1" : "0"

        Task.detached(priority: .userInitiated) {
            let result = Self.runProcess(
                executable: "/usr/bin/sudo",
                arguments: ["-n", "/usr/bin/pmset", "-a", "disablesleep", flag]
            )

            await MainActor.run { [weak self] in
                guard let self else { return }
                self.isToggling = false

                if result.exitCode == 0 {
                    self.needsSudoSetup = false
                    self.errorMessage = nil
                    self.sleepDisabled = target
                    self.onStateChange?(target)
                    self.refreshStatus()
                } else {
                    let combined = (result.stderr + "\n" + result.stdout).lowercased()
                    if combined.contains("password") || combined.contains("terminal") || combined.contains("not allowed") {
                        self.needsSudoSetup = true
                        self.errorMessage = L10n.sudoMissingTitle
                    } else {
                        self.errorMessage = L10n.sudoToggleFailed
                    }
                }
            }
        }
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
                Self.removeFallbackLaunchAgent()
            } else {
                try SMAppService.mainApp.unregister()
                Self.removeFallbackLaunchAgent()
            }
            launchAtLogin = enabled
        } catch {
            // Fallback to LaunchAgent plist if SMAppService declines ad-hoc signed bundle
            if enabled {
                let ok = Self.installFallbackLaunchAgent()
                launchAtLogin = ok
            } else {
                Self.removeFallbackLaunchAgent()
                launchAtLogin = false
            }
        }
    }

    // MARK: - Polling & Wake Sync

    private func startPolling() {
        let timer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshStatus()
            }
        }
        timer.tolerance = 1.5
        pollTimer = timer
    }

    private func observeSystemWake() {
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshStatus()
            }
        }
    }

    // MARK: - Helpers

    private nonisolated static func parseSleepDisabled(from output: String) -> Bool? {
        for rawLine in output.split(whereSeparator: \.isNewline) {
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix("SleepDisabled") else { continue }
            let tokens = trimmed.split(whereSeparator: \.isWhitespace)
            if let last = tokens.last {
                return last == "1"
            }
        }
        return nil
    }

    private struct ProcessResult {
        let exitCode: Int32
        let stdout: String
        let stderr: String
    }

    private nonisolated static func runProcess(executable: String, arguments: [String]) -> ProcessResult {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments

        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            return ProcessResult(exitCode: -1, stdout: "", stderr: error.localizedDescription)
        }

        let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
        let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
        return ProcessResult(
            exitCode: process.terminationStatus,
            stdout: String(data: outData, encoding: .utf8) ?? "",
            stderr: String(data: errData, encoding: .utf8) ?? ""
        )
    }

    private static var launchAgentURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/\(launchAgentLabel).plist")
    }

    private static func readLaunchAtLoginState() -> Bool {
        if SMAppService.mainApp.status == .enabled {
            return true
        }
        return FileManager.default.fileExists(atPath: launchAgentURL.path)
    }

    private static func installFallbackLaunchAgent() -> Bool {
        let appPath = Bundle.main.bundlePath
        let plist: [String: Any] = [
            "Label": launchAgentLabel,
            "ProgramArguments": ["/usr/bin/open", "-a", appPath],
            "RunAtLoad": true,
            "KeepAlive": false
        ]

        do {
            let dir = launchAgentURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
            try data.write(to: launchAgentURL, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    private static func removeFallbackLaunchAgent() {
        try? FileManager.default.removeItem(at: launchAgentURL)
    }
}
