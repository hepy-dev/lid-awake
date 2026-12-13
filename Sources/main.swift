import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var sleepController: SleepController!
    private var systemMonitor: SystemMonitor!
    private var popoverUIState: PopoverUIState!

    private var globalClickMonitor: Any?
    private var localKeyMonitor: Any?
    private var appearanceObservation: NSKeyValueObservation?
    private var lastRenderedIconKey: String?

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let bundleID = Bundle.main.bundleIdentifier {
            let instances = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
            if instances.count > 1 {
                NSApp.terminate(nil)
                return
            }
        }

        NSApp.setActivationPolicy(.accessory)

        sleepController = SleepController()
        systemMonitor = SystemMonitor()
        popoverUIState = PopoverUIState()

        setupPopover()
        setupStatusItem()

        sleepController.onStateChange = { [weak self] _ in
            self?.updateStatusIcon()
        }

        updateStatusIcon()
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        guard let button = statusItem.button else { return }

        button.target = self
        button.action = #selector(handleStatusButtonClick(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])

        appearanceObservation = NSApp.observe(\.effectiveAppearance, options: [.new]) { [weak self] _, _ in
            Task { @MainActor [weak self] in
                self?.updateStatusIcon()
            }
        }
    }

    private func setupPopover() {
        let hostingController = NSHostingController(
            rootView: PopoverView(
                sleepController: sleepController,
                systemMonitor: systemMonitor,
                uiState: popoverUIState,
                onQuit: { NSApp.terminate(nil) }
            )
        )
        hostingController.sizingOptions = [.preferredContentSize]

        let pop = NSPopover()
        pop.contentViewController = hostingController
        pop.behavior = .transient
        pop.animates = true
        pop.delegate = self
        popover = pop
    }

    @objc private func handleStatusButtonClick(_ sender: NSStatusBarButton) {
        togglePopover()
    }

    private func togglePopover() {
        if popover.isShown {
            closePopover()
        } else {
            showPopover()
        }
    }

    private func showPopover() {
        guard let button = statusItem.button else { return }
        sleepController.refreshStatus()
        sleepController.refreshLaunchAtLogin()
        systemMonitor.refreshBattery()

        if !popover.isShown {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
            installDismissMonitors()
        }
    }

    private func closePopover() {
        popover.performClose(nil)
        removeDismissMonitors()
    }

    func popoverDidClose(_ notification: Notification) {
        removeDismissMonitors()
        sleepController.clearTransientErrors()
        popoverUIState.reset()
    }

    private func installDismissMonitors() {
        removeDismissMonitors()
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.closePopover()
            }
        }
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            if event.keyCode == 53 { // Escape
                self?.closePopover()
                return nil
            }
            return event
        }
    }

    private func removeDismissMonitors() {
        if let globalClickMonitor {
            NSEvent.removeMonitor(globalClickMonitor)
            self.globalClickMonitor = nil
        }
        if let localKeyMonitor {
            NSEvent.removeMonitor(localKeyMonitor)
            self.localKeyMonitor = nil
        }
    }

    private func updateStatusIcon() {
        guard let button = statusItem?.button else { return }
        let isAwake = sleepController.sleepDisabled
        let isDark = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let iconKey = "\(isAwake)-\(isDark)"
        guard iconKey != lastRenderedIconKey else { return }
        lastRenderedIconKey = iconKey

        if isAwake {
            let amber = isDark
                ? NSColor(srgbRed: 0.961, green: 0.620, blue: 0.043, alpha: 1.0) // #f59e0b
                : NSColor(srgbRed: 0.851, green: 0.467, blue: 0.024, alpha: 1.0) // #d97706
            let config = NSImage.SymbolConfiguration(pointSize: 14.0, weight: .semibold)
                .applying(NSImage.SymbolConfiguration(paletteColors: [amber]))
            let image = NSImage(systemSymbolName: "sun.max.fill", accessibilityDescription: L10n.statusAwakeA11y)?
                .withSymbolConfiguration(config)
            image?.isTemplate = false
            button.image = image
            button.toolTip = L10n.statusAwakeTooltip
        } else {
            let config = NSImage.SymbolConfiguration(pointSize: 13.5, weight: .regular)
            let image = NSImage(systemSymbolName: "moon.zzz", accessibilityDescription: L10n.statusNormalA11y)?
                .withSymbolConfiguration(config)
            image?.isTemplate = true
            button.image = image
            button.toolTip = L10n.statusNormalTooltip
        }
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.run()
}
