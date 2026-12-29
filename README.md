<p align="center">
  <img src="assets/images/icon.png" width="112" alt="InNOut">
</p>

# InNOut

InNOut **v1.2.0**（基座 FlClash v0.9.1）：把 Tailscale（tsnet）做进 mihomo 内核，与机场代理共存。
包名 `com.follow.clash.dev`，应用名/图标为 **InNOut**，仅发布 Android（arm64-v8a / x86_64）。

- 基座：本仓库（FlClash v0.9.1）
- 内核 fork：[home/clash-meta-innout](http://10.1.30.221:3000/home/clash-meta-innout)（GitHub 镜像 [linlunson/clash-meta-innout](https://github.com/linlunson/clash-meta-innout)，pin `30119bb5`＝`c40eff6d` 同树内容仅移除上游 .github 工具目录：tsnet LocalAPI/急切启动/transport 拆分拨号 + `[DNS] SLOW` 诊断）
- Releases：Forgejo 本仓库 / [GitHub Releases](https://github.com/linlunson/in-n-out/releases)（APK arm64 + x64 双架构）

**截图**（隐私项已打码；节点名与延迟为演示数据）

<p align="center">
  <img src="assets/screenshots/dashboard.png" width="230" alt="Dashboard">
  <img src="assets/screenshots/dashboard_cards.png" width="230" alt="Dashboard cards">
  <img src="assets/screenshots/tailscale.png" width="230" alt="Tailscale settings">
</p>

**版本沿革**

- **v1.2.0**（2026-12-30）：桌面 widget 与观感全线打磨——平面化 2x1 图标行（与启动器图标列对齐）、3x1/4x1 文字与图标同 2x1 尺度、3x1 简写 Tail、平板整体按图标列比例放大（内容/圆角）、套进混淆隧道细框（等距 9.4dp、同心 R 角、手机 4dp / 平板 6dp 线宽）、混淆关即自动退出隧道、主题页新增「Widget 下移对齐图标」开关；仪表盘瀑布流布局、套进隧道开关入 Tailscale 卡头、「隧道状态」改名与默认白名单规则收敛；快捷设置磁贴图标放大 1.5×；切换「套进隧道」即时刷新 widget。
- **v1.1.0**（2026-12-24）：清理与发布——移除调试诊断 `[INN-DIAG]` 与上游 CI workflow（fork 镜像不需要）；「关于」页项目链接与应用内检查更新改指本仓库；子模块地址改相对路径（Forgejo/GitHub 双平台可用，新克隆实测可解析）。
- v1.0.4（2026-12-24）：修复隧道每 30 秒拆建死循环——tailscale 快照轮询重复公告同一批子网路由，`restartVpn` 的瞬时停机清掉了已应用路由守卫，导致每次公告都触发整条隧道重建，TUN 内全部 TCP 连接每 30 秒被杀一遍（京东/微信卡顿真根因；瞬时重启不再清守卫）。
- v1.0.3（2026-12-24）：网络观察不再把「同一网络重新注册」误判为「离开旧网络」而 reset；`updateDns` 同值去重；内核新增 `[DNS] SLOW` 慢查询诊断（>300ms，15s 去重）。
- v1.0.2（2026-12-23）：明文 DNS 兜底——配置组装强制保证至少一条裸 IP 解析器（223.5.5.5 / 119.29.29.29）。（2026-12-28 已移除：前提被 v1.0.4 与访问控制白名单取代，且把国内公共 DNS 并发塞进每个 profile 有竞速抢答/查询泄露副作用。）
- v1.0.1（2026-12-18）：国内直连兜底（见下）。
- v1.0.0（2026-12-18）：Tailscale 集成基线冻结。

**InNOut 增补**

- Tailscale 出站（tsnet in-process）、LocalAPI 状态、子网自动进网段、MagicDNS 三件套
- 流量隔离：tsnet 走 `VpnService.protect`，机场全挂 tailnet 仍在线
- Dashboard：Status 卡底部 VPN (TUN) / Tailscale 点击开关；Tailscale 状态卡（在线节点 + ping，直连灰/中转橙）
- 默认不启动；VPN 关 + Tailscale 开 = tailscale-only（TUN 仅承载 tailnet，其余 DIRECT）
- 后台服务：关闭 App 后 VPN 服务继续运行；重开只显示状态（不重起、不打断隧道），开关状态与运行状态都保留
- 桌面小组件：2x1 / 3x1 / 4x1，左 Tailscale 右「混淆」；块体与桌面两个图标等大（无外圈环）；窄（<160dp）仅图标、宽布局图标+文字；点击打开 App；配色跟随软件主题（白天/黑夜/自动）与主色；Tailscale 套 mihomo 隧道（viaProxy）且双开时两块合并成一整块
- 快捷设置磁贴：九点 InNOut 图标，点击经 QuickAction 开关服务
- 国内直连兜底：单条 `GEOIP,CN,DIRECT` 插在第一条 MATCH 之前（2026-12-28 由 24 条国内域名清单精简而来），默认关；进阶配置 → 国内直连兜底 可开
- 访问控制：默认白名单模式（只让列表内的 App 进入 TUN，其余走系统直连）
- Tailscale Transport：自动（WireGuard UDP + DERP 回退）/ 仅 DERP（TCP 443）/ DERP WebSocket（TCP 443）
- Tailscale 套 mihomo 混淆隧道（`dialer-proxy`，默认 PROXY 组；需 UDP 支持节点），仪表盘 Tailscale 卡与设置页均可切换
- Tools 页 Tailscale 入口置顶；Dashboard Status 卡：Tailscale/翻墙节点名 + IP（点击复制）+ 双开关
- Allow LAN：局域网设备可经手机 mihomo mixed 端口访问 tailnet 子网（身份=手机 tsnet 节点）
- 构建：`source /opt/toolchains/env.sh`（构建机），`flutter build apk --release --split-per-abi --target-platform android-arm64,android-x64 --dart-define-from-file=env.json`；`env.json` 不入库（.gitignore），新克隆先 `echo '{"APP_ENV":"stable"}' > env.json`

以下为上游 FlClash README。

---

<div align="center">

<img src="assets/images/icon.png" alt="FlClash" width="88">

# FlClash

A multi-platform proxy client based on ClashMeta. Simple to use, open source and ad-free.

**English** · [简体中文](README_zh_CN.md)

[![Release](https://img.shields.io/github/v/release/chen08209/FlClash?style=flat-square&label=release)](https://github.com/chen08209/FlClash/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/chen08209/FlClash/total?style=flat-square&logo=github)](https://github.com/chen08209/FlClash/releases)
[![License](https://img.shields.io/github/license/chen08209/FlClash?style=flat-square)](LICENSE)
[![Telegram](https://img.shields.io/badge/Telegram-channel-26A5E4?style=flat-square&logo=telegram&logoColor=white)](https://t.me/FlClash)

[Website](https://chen08209.github.io/FlClash) · [Download](#download) · [Changelog](CHANGELOG.md) · [Build from source](#build-from-source)

</div>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="snapshots/preview-dark.png">
    <img alt="FlClash dashboard on a MacBook and a phone" src="snapshots/preview.png" width="92%">
  </picture>
</p>

## Features

- **One app for Android, Windows, macOS and Linux**, with x64 and ARM64 builds on the desktop.
- **mihomo (Clash.Meta) core** with rule routing, proxy groups, latency tests, system proxy and TUN mode.
- **Profiles** from a subscription link or a file, with a built-in editor, override scripts, and custom rules,
  proxies and proxy groups.
- **Live views** of connections, requests, DNS queries and logs.
- **Material You design with Apple-style interaction**: dynamic color, light and dark themes, continuous corners,
  sheets that snap between heights, and layouts that adapt from phones to desktops.
- **Backup and restore** through WebDAV or a local file.
- **Platform touches**: a Quick Settings tile, per-app proxy and Android TV support on Android; a tray menu and
  global hotkeys on the desktop.
- **Open source and ad-free**, licensed under GPL-3.0.

## Download

Get the latest build from [GitHub Releases](https://github.com/chen08209/FlClash/releases/latest), or open the
[website](https://chen08209.github.io/FlClash#download), which picks the right file for your device.

| Platform | Packages | Notes |
| --- | --- | --- |
| Android | APK for `arm64-v8a`, `armeabi-v7a` and `x86_64` | Most phones use `arm64-v8a`. Also on the F-Droid repository below. |
| Windows 10 and later | Installer (`.exe`) or portable `.zip`, for x64 and ARM64 | Pick ARM64 on Snapdragon and other ARM laptops. |
| macOS 12 and later | DMG for Apple Silicon and Intel | Also on Homebrew. |
| Linux | `.deb`, `.rpm` and AppImage, for x64 and ARM64 | See the tray note below. |

<p>
  <a href="https://chen08209.github.io/FlClash-fdroid-repo/repo?fingerprint=789D6D32668712EF7672F9E58DEEB15FBD6DCEEC5AE7A4371EA72F2AAE8A12FD"><img alt="Get it on F-Droid" src="snapshots/get-it-on-fdroid.svg" height="56"></a>
  <a href="https://github.com/chen08209/FlClash/releases/latest"><img alt="Get it on GitHub" src="snapshots/get-it-on-github.svg" height="56"></a>
</p>

**Homebrew**

```bash
brew tap chen08209/tap
brew install --cask flclash
```

**Linux tray icon**

The `.deb` package installs its own dependencies. With the AppImage or the `.rpm`, install the AyatanaAppIndicator
library so the tray icon can show:

```bash
sudo apt-get install libayatana-appindicator3-1   # Debian and Ubuntu
sudo dnf install libayatana-appindicator-gtk3     # Fedora
```

## Usage

**Import a profile from a link.** Opening a link in this form imports the subscription into FlClash. The `clashmeta://`
and `flclash://` schemes work the same way.

```text
clash://install-config?url=<URL-encoded subscription link>
```

**Automate on Android.** Tasker, MacroDroid and similar apps can start, stop or toggle the proxy by starting an
activity with one of these actions:

```text
com.follow.clash.action.START
com.follow.clash.action.STOP
com.follow.clash.action.TOGGLE
```

From a computer, the same works over adb:

```bash
adb shell am start -a com.follow.clash.action.TOGGLE
```

## Build from source

You need [Flutter](https://docs.flutter.dev/get-started/install) 3.47 (release builds use 3.47.6),
[Go](https://go.dev/dl/) 1.27 and [Rust](https://rustup.rs/) installed through rustup. Each platform builds on its own
host, except Android, which builds anywhere.

```bash
git clone --recursive https://github.com/chen08209/FlClash.git
cd FlClash
flutter pub get
dart setup.dart android   # or windows, macos, linux
```

Packages land in `dist/`. The Go core and the Rust libraries are compiled as part of the Flutter build.

| Platform | Also needed |
| --- | --- |
| Android | Android SDK with the NDK. Add `--arch arm64` to build a single ABI. |
| Windows | GCC (MinGW-w64) for the core and [Inno Setup](https://jrsoftware.org/isinfo.php) 6 for the installer. |
| macOS | Xcode and Node.js. The script installs `appdmg` through npm. |
| Linux | Debian or Ubuntu. The script installs the build packages with apt and downloads `appimagetool`. |

Run `dart setup.dart --help` for the remaining options, such as `--targets` to build only some package formats.

## Support

Starring the repository is the easiest way to support the project. Questions and announcements go to the
[Telegram channel](https://t.me/FlClash); bugs and feature requests go to
[GitHub Issues](https://github.com/chen08209/FlClash/issues).

<a href="https://star-history.com/#chen08209/FlClash&Date">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=chen08209/FlClash&type=Date&theme=dark">
    <img alt="Star history" src="https://api.star-history.com/svg?repos=chen08209/FlClash&type=Date" width="640">
  </picture>
</a>

## License

FlClash is released under the [GPL-3.0 license](LICENSE).
