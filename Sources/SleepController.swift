import AppKit
import Foundation
import os
import ServiceManagement

@MainActor
final class SleepController: ObservableObject {
    @Published private(set) var sleepDisabled: Bool = false
    @Published private(set) var isToggling: Bool = false
    @Published private(set) var needsSudoSetup: Bool = false
    @Published private(set) var launchAtLogin = false
    @Published private var readFailed = false
    @Published private var toggleError: String?
    @Published private var loginError: String?

    var errorMessage: String? {
        let messages = [toggleError, loginError, readFailed ? L10n.sleepReadFailed : nil].compactMap { $0 }
        return messages.isEmpty ? nil : messages.joined(separator: "\n")
    }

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
    private var generation = 0
    private var refreshInFlight = false
    private let run: @MainActor (String, [String]) async -> ProcessResult
    private let login: LoginItems

    init(login: LoginItems, run: @escaping @MainActor (String, [String]) async -> ProcessResult) {
        self.login = login
        self.run = run
        refreshLaunchAtLogin()
    }

    convenience init() {
        self.init(login: .system) { await Self.runProcess($0, $1) }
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
        guard !refreshInFlight, !isToggling else { return }
        refreshInFlight = true
        generation += 1
        let request = generation
        Task {
            let result = await run("/usr/bin/pmset", ["-g"])
            refreshInFlight = false
            guard request == generation else {
                // A toggle invalidated this read. Catch up if its own refresh was coalesced.
                refreshStatus()
                return
            }
            readFailed = result.exitCode != 0
            // An unconfigured Mac may omit SleepDisabled entirely.
            guard !readFailed, let parsed = Self.parseSleepDisabled(from: result.stdout) else { return }
            updateSleepState(parsed)
        }
    }

    private func updateSleepState(_ value: Bool) {
        guard sleepDisabled != value else { return }
        sleepDisabled = value
        onStateChange?(value)
    }

    func clearTransientErrors() {
        loginError = nil
        if !needsSudoSetup { toggleError = nil }
    }

    func setSleepDisabled(_ target: Bool) {
        guard !isToggling else { return }
        if target == sleepDisabled && !needsSudoSetup && toggleError == nil && !readFailed {
            return
        }

        generation += 1
        isToggling = true
        let flag = target ? "1" : "0"
        Task {
            defer {
                isToggling = false
                refreshStatus()
            }
            let result = await run("/usr/bin/sudo", ["-n", "/usr/bin/pmset", "-a", "disablesleep", flag])
            needsSudoSetup = false
            if result.timedOut {
                toggleError = L10n.toggleTimedOut
            } else if result.exitCode == 0 {
                toggleError = nil
                updateSleepState(target)
            } else {
                let message = (result.stderr + "\n" + result.stdout).lowercased()
                needsSudoSetup = ["password", "terminal is required", "not allowed", "not in the sudoers"]
                    .contains { message.contains($0) }
                toggleError = needsSudoSetup ? L10n.sudoMissingTitle : L10n.sudoToggleFailed
            }
        }
    }

    // MARK: - Login Items

    struct LoginState {
        var main: SMAppService.Status
        var fallback: SMAppService.Status?
        var enabled: Bool {
            // A newly written plist can report .notFound until the next login.
            main == .enabled || (fallback != nil && fallback != .requiresApproval)
        }
        var requiresApproval: Bool { main == .requiresApproval || fallback == .requiresApproval }
    }

    struct LoginItems {
        let read: () -> LoginState
        let register: () throws -> Void
        let unregister: () throws -> Void
        let installFallback: () throws -> Void
        let removeFallback: () throws -> Void

        @MainActor static var system: Self {
            Self(read: SleepController.readLaunchAtLoginState,
                 register: { try SMAppService.mainApp.register() },
                 unregister: { try SMAppService.mainApp.unregister() },
                 installFallback: SleepController.installFallbackLaunchAgent,
                 removeFallback: { try FileManager.default.removeItem(at: SleepController.launchAgentURL) })
        }
    }

    func refreshLaunchAtLogin() {
        let state = login.read()
        if launchAtLogin != state.enabled { loginError = nil }
        launchAtLogin = state.enabled
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        let before = login.read()
        loginError = nil
        defer {
            let after = login.read()
            launchAtLogin = after.enabled
            if enabled && !after.enabled && after.requiresApproval {
                loginError = L10n.loginApproval
            } else if after.enabled != enabled && loginError == nil {
                loginError = enabled ? L10n.loginEnableFailed : L10n.loginDisableFailed
            }
        }

        if enabled {
            // Never bypass a user's Login Items decision by installing a second entry.
            guard !before.requiresApproval else { return }
            do {
                try login.register()
            } catch {
                let current = login.read()
                guard !current.enabled, !current.requiresApproval else { return }
                do { try login.installFallback() } catch { loginError = L10n.loginEnableFailed }
                return
            }
            guard login.read().main == .enabled else { return }
        } else if before.main == .enabled || before.main == .requiresApproval {
            do { try login.unregister() } catch { loginError = L10n.loginDisableFailed }
        }

        if before.fallback != nil {
            do { try login.removeFallback() } catch { loginError = L10n.loginCleanupFailed }
        }
    }

    // MARK: - Polling & Wake Sync

    private func startPolling() {
        let timer = Timer.scheduledTimer(withTimeInterval: 30.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshStatus()
            }
        }
        timer.tolerance = 5.0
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

    nonisolated static func parseSleepDisabled(from output: String) -> Bool? {
        var value: Bool?
        for rawLine in output.split(whereSeparator: \.isNewline) {
            let tokens = rawLine.split(whereSeparator: \.isWhitespace)
            guard tokens.first == "SleepDisabled" else { continue }
            guard value == nil, tokens.count >= 2, tokens[1] == "0" || tokens[1] == "1" else { return nil }
            if tokens.count > 2 {
                let suffix = tokens[2]
                guard suffix.hasPrefix("(") || suffix.hasPrefix("#") || suffix.hasPrefix("//") else { return nil }
            }
            value = tokens[1] == "1"
        }
        return value
    }

    struct ProcessResult {
        var exitCode: Int32
        var stdout = ""
        var stderr = ""
        var timedOut = false
    }

    nonisolated static func runProcess(_ executable: String, _ arguments: [String],
                                       timeout: TimeInterval = 6) async -> ProcessResult {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                continuation.resume(returning: execute(executable, arguments, timeout: timeout))
            }
        }
    }

    private nonisolated static func execute(_ executable: String, _ arguments: [String],
                                            timeout: TimeInterval) -> ProcessResult {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.standardInput = FileHandle.nullDevice

        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe

        let finished = DispatchGroup()
        finished.enter()
        process.terminationHandler = { _ in finished.leave() }
        do {
            try process.run()
        } catch {
            finished.leave()
            return ProcessResult(exitCode: -1, stderr: error.localizedDescription)
        }

        // Drain both streams while the process runs. The deadline also covers inherited pipe writers.
        let queue = DispatchQueue(label: "com.lidawake.pipe-read", qos: .utility)
        func drain(_ handle: FileHandle, into buffer: OSAllocatedUnfairLock<Data>) -> DispatchIO {
            finished.enter()
            let channel = DispatchIO(type: .stream, fileDescriptor: handle.fileDescriptor, queue: queue) { _ in
                try? handle.close()
            }
            channel.read(offset: 0, length: .max, queue: queue) { done, data, _ in
                if let data { buffer.withLock { $0.append(contentsOf: data) } }
                if done { finished.leave() }
            }
            return channel
        }
        let stdout = OSAllocatedUnfairLock(initialState: Data())
        let stderr = OSAllocatedUnfairLock(initialState: Data())
        let channels = [drain(outPipe.fileHandleForReading, into: stdout),
                        drain(errPipe.fileHandleForReading, into: stderr)]
        defer { channels.forEach { $0.close(flags: .stop) } }
        if finished.wait(timeout: .now() + timeout) == .timedOut {
            if process.isRunning {
                process.terminate()
                if finished.wait(timeout: .now() + 0.25) == .timedOut, process.isRunning {
                    kill(process.processIdentifier, SIGKILL)
                }
            }
            return ProcessResult(exitCode: -1, timedOut: true)
        }
        return ProcessResult(exitCode: process.terminationStatus,
                             stdout: stdout.withLock { String(decoding: $0, as: UTF8.self) },
                             stderr: stderr.withLock { String(decoding: $0, as: UTF8.self) })
    }

    private static var launchAgentURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/\(launchAgentLabel).plist")
    }

    private static func readLaunchAtLoginState() -> LoginState {
        let exists = FileManager.default.fileExists(atPath: launchAgentURL.path)
        return LoginState(main: SMAppService.mainApp.status,
                          fallback: exists ? SMAppService.statusForLegacyPlist(at: launchAgentURL) : nil)
    }

    private static func installFallbackLaunchAgent() throws {
        let appPath = Bundle.main.bundlePath
        let plist: [String: Any] = [
            "Label": launchAgentLabel,
            "ProgramArguments": ["/usr/bin/open", "-a", appPath],
            "RunAtLoad": true,
            "KeepAlive": false
        ]

        let dir = launchAgentURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        try data.write(to: launchAgentURL, options: .atomic)
    }
}
