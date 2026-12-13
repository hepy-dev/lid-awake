import Foundation

enum L10n {
    static var isChinese: Bool {
        if let override = ProcessInfo.processInfo.environment["LID_AWAKE_LANG"]?.lowercased() {
            if override.hasPrefix("en") { return false }
            if override.hasPrefix("zh") { return true }
        }
        guard let primary = Locale.preferredLanguages.first?.lowercased() else {
            return false
        }
        return primary.hasPrefix("zh")
    }

    private static func t(_ zh: String, _ en: String) -> String {
        isChinese ? zh : en
    }

    static var headerAwakeTitle: String { t("合盖保持运行", "Stay Awake on Lid Close") }
    static var headerNormalTitle: String { t("合盖正常睡眠", "Normal Sleep on Lid Close") }
    static var headerAwakeSubtitle: String { t("系统休眠已关闭", "System sleep disabled") }
    static var headerNormalSubtitle: String { t("按默认策略休眠", "Default sleep behavior") }

    static var segmentNormal: String { t("正常睡眠", "Normal Sleep") }
    static var segmentDisableSleep: String { t("禁止睡眠", "Stay Awake") }

    static var networkHotspot: String { t("个人热点已连接", "Personal Hotspot") }
    static var networkWifiHotspotHint: String { t("普通 Wi-Fi · 记得切热点", "Wi-Fi · Switch to Hotspot?") }
    static var networkWifi: String { t("普通 Wi-Fi", "Wi-Fi") }
    static var networkEthernet: String { t("有线网络", "Ethernet") }
    static var networkOffline: String { t("未连接网络", "Offline") }
    static var networkChecking: String { t("检测网络状态", "Checking network") }

    static var sudoMissingTitle: String { t("尚未配置免密权限", "Passwordless sudo not set") }
    static var sudoToggleFailed: String { t("切换失败，请重试", "Toggle failed, please retry") }
    static var toggleTimedOut: String { t("切换超时，请重试", "Toggle timed out. Try again.") }
    static var sleepReadFailed: String { t("读取休眠状态失败，仍可手动切换", "Could not read sleep status. You can still switch manually.") }
    static var sudoNoticeSubtitle: String {
        t("在终端运行一次脚本即可免密切换", "Run the setup script once in Terminal")
    }
    static var copiedCommand: String { t("已复制命令", "Command Copied") }
    static var copySetupCommand: String { t("复制配置命令", "Copy Setup Command") }

    static var launchAtLogin: String { t("开机自启", "Launch at Login") }
    static var loginApproval: String { t("请在系统设置的“登录项”中允许自启", "Allow LidAwake in System Settings → Login Items.") }
    static var loginEnableFailed: String { t("未能开启开机自启", "Could not enable launch at login.") }
    static var loginDisableFailed: String { t("未能关闭开机自启，请检查登录项", "Could not disable launch at login. Check Login Items.") }
    static var loginCleanupFailed: String { t("未能移除备用自启项，请检查登录项", "Could not remove the fallback login item. Check Login Items.") }
    static var accessibilityEnabled: String { t("已开启", "Enabled") }
    static var accessibilityDisabled: String { t("已关闭", "Disabled") }
    static var quit: String { t("退出", "Quit") }

    static var statusAwakeA11y: String { t("已禁止睡眠", "Sleep disabled") }
    static var statusAwakeTooltip: String { t("LidAwake · 已禁止睡眠", "LidAwake · Sleep Disabled") }
    static var statusNormalA11y: String { t("正常睡眠", "Normal sleep") }
    static var statusNormalTooltip: String { t("LidAwake · 正常睡眠", "LidAwake · Normal Sleep") }
}
