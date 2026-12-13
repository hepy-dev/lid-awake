import Foundation
import ServiceManagement

@main @MainActor
enum SleepControllerTests {
    typealias Result = SleepController.ProcessResult
    static var checks = 0

    static func check(_ condition: Bool, line: Int = #line) {
        guard condition else {
            print("SleepControllerTests.swift:\(line): check failed")
            exit(1)
        }
        checks += 1
    }

    static func until(_ condition: () -> Bool, line: Int = #line) async {
        let deadline = ContinuousClock.now + .seconds(3)
        while !condition() {
            if ContinuousClock.now >= deadline { check(false, line: line) }
            try? await Task.sleep(for: .milliseconds(5))
        }
    }

    static var noLogin: SleepController.LoginItems {
        .init(read: { .init(main: .notRegistered) }, register: {}, unregister: {},
              installFallback: {}, removeFallback: {})
    }

    static func parsing() {
        let parse = SleepController.parseSleepDisabled
        check(parse("System-wide power settings:\n  SleepDisabled\t0\n") == false)
        check(parse("SleepDisabled 1") == true)
        check(parse("SleepDisabled 0 (sleep prevented by another app)") == false)
        check(parse("SleepDisabled 1 # comment ending in 0") == true)
        for invalid in ["", "sleep 1", "SleepDisabledExtra 1", "SleepDisabled", "SleepDisabled 2",
                        "SleepDisabled 01", "SleepDisabled 1x", "SleepDisabled yes 1", "SleepDisabled 0 1",
                        "SleepDisabled 1\nSleepDisabled 0"] {
            check(parse(invalid) == nil)
        }
    }

    static func staleRefresh() async {
        var pending: CheckedContinuation<Result, Never>?
        var reads = 0
        let controller = SleepController(login: noLogin) { command, args in
            if command == "/usr/bin/sudo" {
                check(args.last == "1")
                return Result(exitCode: 0)
            }
            reads += 1
            if reads == 1 { return await withCheckedContinuation { pending = $0 } }
            return Result(exitCode: 0, stdout: "sleep 0") // SleepDisabled omitted
        }
        var changes: [Bool] = []
        controller.onStateChange = { changes.append($0) }
        controller.refreshStatus()
        await until { pending != nil }
        controller.refreshStatus()
        controller.setSleepDisabled(true)
        await until { !controller.isToggling }
        check(reads == 1 && controller.sleepDisabled)
        pending?.resume(returning: Result(exitCode: 0, stdout: "SleepDisabled 0"))
        await until { reads == 2 }
        check(changes == [true] && controller.sleepDisabled && controller.errorMessage == nil)
    }

    static func failedRead() async {
        var reads = 0
        let controller = SleepController(login: noLogin) { command, _ in
            if command == "/usr/bin/pmset" {
                reads += 1
                return Result(exitCode: reads == 1 ? 1 : 0)
            }
            return Result(exitCode: 0)
        }
        controller.refreshStatus()
        await until { controller.errorMessage == L10n.sleepReadFailed }
        controller.clearTransientErrors()
        check(controller.errorMessage == L10n.sleepReadFailed)
        controller.setSleepDisabled(false) // Same as cached value: retry must still run.
        check(controller.isToggling)
        await until { reads == 2 && controller.errorMessage == nil }
        check(!controller.isToggling && !controller.sleepDisabled)
    }

    static func commands() async {
        let rows = 50_000
        let writer = """
        BEGIN {
            for (i = 0; i < \(rows); i++) {
                print "out:" i
                print "err:" i > "/dev/stderr"
            }
            exit 7
        }
        """
        let large = await SleepController.runProcess("/usr/bin/awk", [writer])
        check(large.exitCode == 7)
        check(large.stdout.utf8.elementsEqual((0..<rows).map { "out:\($0)\n" }.joined().utf8))
        check(large.stderr.utf8.elementsEqual((0..<rows).map { "err:\($0)\n" }.joined().utf8))

        let scripts = ["echo 'sudo: a password is required' >&2; exit 1", "exit 2", "exec /bin/sleep 10", "exit 0"]
        var attempts = 0
        let controller = SleepController(login: noLogin) { command, _ in
            guard command == "/usr/bin/sudo" else { return Result(exitCode: 0) }
            let script = scripts[attempts]
            attempts += 1
            return await SleepController.runProcess("/bin/sh", ["-c", script], timeout: 0.5)
        }
        let expected: [(target: Bool, error: String?)] = [
            (true, L10n.sudoMissingTitle), (false, L10n.sudoToggleFailed),
            (true, L10n.toggleTimedOut), (true, nil)
        ]
        for (target, error) in expected {
            controller.setSleepDisabled(target)
            check(controller.isToggling)
            await until { !controller.isToggling }
            let needsSetup = error == L10n.sudoMissingTitle
            check(controller.errorMessage == error && controller.needsSudoSetup == needsSetup)
            controller.clearTransientErrors()
            check(controller.errorMessage == (needsSetup ? error : nil) && controller.needsSudoSetup == needsSetup)
        }
    }

    static func loginItems() {
        enum Failure: Error { case denied }
        var state = SleepController.LoginState(main: .notRegistered)
        var rejectRegistration = false
        var rejectRemoval = false
        let login = SleepController.LoginItems(
            read: { state },
            register: {
                if rejectRegistration { throw Failure.denied }
                state.main = .requiresApproval
            },
            unregister: { throw Failure.denied },
            installFallback: { state.fallback = .notFound },
            removeFallback: {
                if rejectRemoval { throw Failure.denied }
                state.fallback = nil
            })
        let controller = SleepController(login: login) { _, _ in fatalError("Unexpected command") }
        controller.setLaunchAtLogin(true)
        check(!controller.launchAtLogin && controller.errorMessage == L10n.loginApproval)
        check(state.fallback == nil)
        state.main = .enabled
        controller.refreshLaunchAtLogin()
        check(controller.launchAtLogin && controller.errorMessage == nil)
        controller.setLaunchAtLogin(false)
        check(controller.launchAtLogin && controller.errorMessage == L10n.loginDisableFailed)

        state.main = .notRegistered
        rejectRegistration = true
        controller.setLaunchAtLogin(true)
        check(controller.launchAtLogin && state.fallback == .notFound && controller.errorMessage == nil)
        rejectRemoval = true
        controller.setLaunchAtLogin(false)
        check(controller.launchAtLogin && controller.errorMessage == L10n.loginCleanupFailed)
        rejectRemoval = false
        controller.setLaunchAtLogin(false)
        check(!controller.launchAtLogin && state.fallback == nil && controller.errorMessage == nil)

        controller.setLaunchAtLogin(true)
        state.fallback = .enabled
        controller.refreshLaunchAtLogin()
        check(controller.launchAtLogin)
        state.fallback = .requiresApproval
        controller.refreshLaunchAtLogin()
        check(!controller.launchAtLogin)
        controller.setLaunchAtLogin(true)
        check(!controller.launchAtLogin && controller.errorMessage == L10n.loginApproval)
        controller.setSleepDisabled(false)
        check(!controller.isToggling)
        controller.clearTransientErrors()
        controller.refreshLaunchAtLogin()
        check(controller.errorMessage == nil && !controller.launchAtLogin)
    }

    static func main() async {
        parsing()
        await staleRefresh()
        await failedRead()
        await commands()
        loginItems()
        print("SleepController: \(checks) checks passed")
    }
}
