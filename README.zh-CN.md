# LidAwake

[English](./README.md) | 简体中文

轻量、零第三方依赖的原生 macOS 菜单栏工具，用于一键开关合盖防休眠（`pmset -a disablesleep 0/1`），并直观显示个人热点、网络与电量状态。

纯原生 `AppKit` + `SwiftUI` + `Network` + `IOKit` + `ServiceManagement` 编写，无 Electron、无 WebView，常驻占用极低。

## 核心特性

- **一键切换合盖休眠策略**：点击菜单栏图标（左键或右键均可）弹出紧凑状态卡片，通过分段滑块在「正常睡眠 (`0`)」与「禁止睡眠 (`1`)」之间切换：
  - 正常睡眠：系统单色 `moon.zzz` 图标
  - 禁止睡眠：暖琥珀色高亮 `sun.max.fill` 图标
- **零权限热点与网络感知**：通过 `NWPathMonitor`（`isExpensive`）配合 `172.20.10.x` 网段回退检测 iPhone 个人热点、Wi-Fi、有线网络与离线状态，无需定位或 Wi-Fi 隐私权限。
- **实时电量显示**：通过 `IOKit` 读取内置电池百分比与外接电源状态。
- **最小权限免密方案**：应用始终以普通用户运行，仅通过 `/etc/sudoers.d/lid-awake` 精确放行两条 `pmset` 命令，不整包提权、不存密码。
- **开机自启**：优先使用 `SMAppService`，对本地 ad-hoc 签名包自动回退至 `LaunchAgent`。

## 环境要求

- macOS 14.0 (Sonoma) 及以上（支持 Apple Silicon 与 Intel）
- Xcode Command Line Tools（`xcode-select --install`）

## 构建与安装

```bash
git clone https://github.com/hepy-dev/lid-awake.git
cd lid-awake
./scripts/build.sh
```

脚本会按当前本机架构自动编译 Swift 源码、生成应用图标、打包辅助脚本、进行本地 ad-hoc 签名并安装到 `/Applications/LidAwake.app`。

如果只想编译到 `build/LidAwake.app` 而不覆盖 `/Applications`：

```bash
./scripts/build.sh --no-install
```

## 配置免密权限（一次性）

修改 `pmset -a disablesleep` 需要管理员权限。运行一次以下脚本即可经 `visudo -cf` 语法校验后写入 `/etc/sudoers.d/lid-awake`：

```bash
sudo ./scripts/setup-sudoers.sh
```

该规则仅允许当前用户免密执行以下两条精确命令：

```text
/usr/bin/pmset -a disablesleep 0
/usr/bin/pmset -a disablesleep 1
```

如果安装应用后尚未配置权限，在菜单栏弹窗点击切换时会自动提示，并提供「复制配置命令」按钮（自动指向应用包内自带的脚本路径）。

## 卸载

1. 在弹窗中切回「正常睡眠」（或执行 `sudo pmset -a disablesleep 0`），关闭「开机自启」并退出应用。
2. 移除免密规则：

```bash
sudo ./scripts/uninstall-sudoers.sh
# 若已删除源码目录，可直接运行应用包内脚本：
sudo '/Applications/LidAwake.app/Contents/Resources/uninstall-sudoers.sh'
```

3. 删除 `/Applications/LidAwake.app`（如存在，一并移除 `~/Library/LaunchAgents/com.lidawake.app.plist`）。

## 目录结构

```text
.
├── Resources/
│   └── Info.plist                # 菜单栏常驻应用元信息（LSUIElement）
├── Sources/
│   ├── main.swift                # 状态栏图标、弹窗生命周期与外观同步
│   ├── PopoverView.swift         # SwiftUI 弹窗界面与分段切换控件
│   ├── SleepController.swift     # pmset 状态轮询/切换与开机自启管理
│   ├── SystemMonitor.swift       # NWPathMonitor 热点检测与 IOKit 电量监测
│   └── Theme.swift               # 明暗自适应语义颜色与动效刻度
└── scripts/
    ├── build.sh                  # 纯 swiftc 编译、图标生成与本地签名
    ├── generate-icon.swift       # 程序化生成 AppIcon.iconset
    ├── setup-sudoers.sh          # 带 visudo 校验的最小权限 sudoers 配置脚本
    └── uninstall-sudoers.sh      # sudoers 清理脚本
```

## 使用注意

开启「禁止睡眠」后，合上电脑盖系统仍会持续运行。请勿在 `disablesleep = 1` 状态下把电脑放进密闭内胆包，以免过热或耗尽电量。

## 开源协议

[MIT](./LICENSE) © 2026 hepy-dev
