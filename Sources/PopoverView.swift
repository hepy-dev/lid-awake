import AppKit
import SwiftUI

@MainActor
final class PopoverUIState: ObservableObject {
    @Published var copiedCommand = false
    @Published var quitHovered = false

    func reset() {
        copiedCommand = false
        quitHovered = false
    }
}

struct PopoverView: View {
    @ObservedObject var sleepController: SleepController
    @ObservedObject var systemMonitor: SystemMonitor
    @ObservedObject var uiState: PopoverUIState
    let onQuit: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var segmentNamespace

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            headerSection
            segmentedToggle
            environmentRow

            if sleepController.needsSudoSetup || sleepController.errorMessage != nil {
                sudoNoticeSection
            }

            Rectangle()
                .fill(Theme.hairline)
                .frame(height: 0.5)
                .padding(.top, 2)

            footerSection
        }
        .padding(.horizontal, 14)
        .padding(.top, 13)
        .padding(.bottom, 10)
        .frame(width: 264)
        .animation(reduceMotion ? nil : Theme.easeOpen, value: sleepController.sleepDisabled)
        .animation(reduceMotion ? nil : Theme.easeOpen, value: sleepController.needsSudoSetup)
    }

    // MARK: - Header

    private var headerSection: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(sleepController.sleepDisabled ? L10n.headerAwakeTitle : L10n.headerNormalTitle)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(Theme.labelPrimary)

                Text(sleepController.sleepDisabled ? L10n.headerAwakeSubtitle : L10n.headerNormalSubtitle)
                    .font(.system(size: 11.5, weight: .regular))
                    .foregroundStyle(Theme.labelSecondary)
            }

            Spacer(minLength: 8)

            if sleepController.isToggling {
                ProgressView()
                    .controlSize(.mini)
                    .scaleEffect(0.85)
                    .padding(.top, 3)
            } else {
                Circle()
                    .fill(sleepController.sleepDisabled ? Theme.amberAccent : Theme.labelTertiary.opacity(0.38))
                    .frame(width: 7, height: 7)
                    .padding(.top, 5)
                    .accessibilityHidden(true)
            }
        }
    }

    // MARK: - Satin Sunken Segmented Toggle

    private var segmentedToggle: some View {
        HStack(spacing: 2) {
            segmentButton(
                title: L10n.segmentNormal,
                symbol: "moon.zzz",
                isActive: !sleepController.sleepDisabled,
                activeTint: Theme.labelPrimary
            ) {
                sleepController.setSleepDisabled(false)
            }

            segmentButton(
                title: L10n.segmentDisableSleep,
                symbol: "sun.max.fill",
                isActive: sleepController.sleepDisabled,
                activeTint: Theme.amberAccent
            ) {
                sleepController.setSleepDisabled(true)
            }
        }
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Theme.surfaceSunken)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(Theme.hairline, lineWidth: 0.5)
        )
        .disabled(sleepController.isToggling)
    }

    private func segmentButton(
        title: String,
        symbol: String,
        isActive: Bool,
        activeTint: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(isActive ? activeTint : Theme.labelTertiary)
                    .accessibilityHidden(true)

                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(isActive ? Theme.labelPrimary : Theme.labelSecondary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 28)
            .background {
                if isActive {
                    RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                        .fill(Theme.surfaceRaised)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                                .strokeBorder(Theme.hairline, lineWidth: 0.5)
                        )
                        .shadow(color: Theme.thumbShadow, radius: 2, x: 0, y: 1)
                        .matchedGeometryEffect(id: "activeSegment", in: segmentNamespace)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(SatinPressButtonStyle(reduceMotion: reduceMotion))
    }

    // MARK: - Network & Battery Strip

    private var shouldHighlightHotspotReminder: Bool {
        sleepController.sleepDisabled && (systemMonitor.networkState == .wifi || systemMonitor.networkState == .offline)
    }

    private var networkDisplay: (symbol: String, text: String, tint: Color) {
        switch systemMonitor.networkState {
        case .hotspot:
            return ("personalhotspot", L10n.networkHotspot, Theme.success)
        case .wifi:
            if sleepController.sleepDisabled {
                return ("wifi.exclamationmark", L10n.networkWifiHotspotHint, Theme.warning)
            }
            return ("wifi", L10n.networkWifi, Theme.labelSecondary)
        case .ethernet:
            return ("network", L10n.networkEthernet, Theme.labelSecondary)
        case .offline:
            return ("wifi.slash", L10n.networkOffline, Theme.warning)
        case .unknown:
            return ("wifi", L10n.networkChecking, Theme.labelTertiary)
        }
    }

    private var environmentRow: some View {
        let info = networkDisplay

        return HStack(spacing: 6) {
            Image(systemName: info.symbol)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(info.tint)
                .frame(width: 14, alignment: .center)
                .accessibilityHidden(true)

            Text(info.text)
                .font(.system(size: 11.5, weight: shouldHighlightHotspotReminder ? .medium : .regular))
                .foregroundStyle(shouldHighlightHotspotReminder ? Theme.warning : Theme.labelSecondary)
                .lineLimit(1)

            Spacer(minLength: 6)

            if let pct = systemMonitor.batteryPercentage {
                HStack(spacing: 2) {
                    if systemMonitor.isPluggedIn {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(Theme.labelTertiary)
                            .accessibilityHidden(true)
                    }
                    Text("\(pct)%")
                        .font(.system(size: 11, weight: .regular).monospacedDigit())
                        .foregroundStyle(Theme.labelTertiary)
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(shouldHighlightHotspotReminder ? Theme.amberSoftFill : Theme.surfaceRow)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(shouldHighlightHotspotReminder ? Theme.amberSoftBorder : Color.clear, lineWidth: 0.5)
        )
    }

    // MARK: - Sudo Setup Notice (Shown Only When Needed)

    private var sudoNoticeSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(sleepController.errorMessage ?? L10n.sudoMissingTitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.labelPrimary)

                if sleepController.needsSudoSetup {
                    Text(L10n.sudoNoticeSubtitle)
                        .font(.system(size: 11, weight: .regular))
                        .foregroundStyle(Theme.labelSecondary)
                }
            }

            if sleepController.needsSudoSetup {
                Button(action: copySetupCommand) {
                    HStack(spacing: 5) {
                        ZStack {
                            Image(systemName: "doc.on.doc")
                                .font(.system(size: 11, weight: .medium))
                                .opacity(uiState.copiedCommand ? 0 : 1)
                                .scaleEffect(uiState.copiedCommand ? 0.65 : 1)

                            Image(systemName: "checkmark")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Theme.success)
                                .opacity(uiState.copiedCommand ? 1 : 0)
                                .scaleEffect(uiState.copiedCommand ? 1 : 0.65)
                        }
                        .frame(width: 13, height: 13)
                        .accessibilityHidden(true)

                        Text(uiState.copiedCommand ? L10n.copiedCommand : L10n.copySetupCommand)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(Theme.labelPrimary)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 27)
                    .background(
                        RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                            .fill(Theme.surfaceRaised)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                            .strokeBorder(Theme.controlBorder, lineWidth: 0.5)
                    )
                }
                .buttonStyle(SatinPressButtonStyle(reduceMotion: reduceMotion))
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Theme.amberSoftFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Theme.amberSoftBorder, lineWidth: 0.5)
        )
    }

    private func copySetupCommand() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(SleepController.sudoSetupCommand, forType: .string)

        withAnimation(reduceMotion ? nil : Theme.easeFast) {
            uiState.copiedCommand = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak uiState] in
            Task { @MainActor in
                withAnimation(reduceMotion ? nil : Theme.easeFast) {
                    uiState?.copiedCommand = false
                }
            }
        }
    }

    // MARK: - Footer

    private var footerSection: some View {
        HStack(spacing: 8) {
            Button(action: {
                sleepController.setLaunchAtLogin(!sleepController.launchAtLogin)
            }) {
                HStack(spacing: 7) {
                    Text(L10n.launchAtLogin)
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(Theme.labelSecondary)

                    SatinMiniSwitch(isOn: sleepController.launchAtLogin, reduceMotion: reduceMotion)
                }
                .padding(.vertical, 2)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.launchAtLogin)
            .accessibilityValue(sleepController.launchAtLogin ? L10n.accessibilityEnabled : L10n.accessibilityDisabled)

            Spacer()

            Button(action: onQuit) {
                Text(L10n.quit)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(uiState.quitHovered ? Theme.labelPrimary : Theme.labelSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(uiState.quitHovered ? Theme.surfaceHover : Color.clear)
                    )
            }
            .buttonStyle(SatinPressButtonStyle(reduceMotion: reduceMotion))
            .onHover { hovering in
                withAnimation(reduceMotion ? nil : Theme.easeFast) {
                    uiState.quitHovered = hovering
                }
            }
        }
    }
}

private struct SatinMiniSwitch: View {
    let isOn: Bool
    let reduceMotion: Bool
    @Environment(\.colorScheme) private var colorScheme

    private var knobColor: Color {
        if isOn && colorScheme == .dark {
            return Color(nsColor: NSColor(srgbRed: 0.11, green: 0.11, blue: 0.12, alpha: 1.0))
        }
        return Color.white
    }

    var body: some View {
        ZStack(alignment: isOn ? .trailing : .leading) {
            Capsule(style: .continuous)
                .fill(isOn ? Theme.labelPrimary : Theme.surfaceSunken)
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(isOn ? Color.clear : Theme.controlBorder, lineWidth: 0.5)
                )
                .frame(width: 28, height: 16)

            Circle()
                .fill(knobColor)
                .shadow(color: Color.black.opacity(0.18), radius: 1.5, x: 0, y: 0.5)
                .frame(width: 12, height: 12)
                .padding(2)
        }
        .animation(reduceMotion ? nil : Theme.easeOpen, value: isOn)
        .accessibilityHidden(true)
    }
}

private struct SatinPressButtonStyle: ButtonStyle {
    let reduceMotion: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? Theme.pressScale : 1.0)
            .animation(reduceMotion ? nil : Theme.easeFast, value: configuration.isPressed)
    }
}
