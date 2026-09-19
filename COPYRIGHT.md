# Copyright / 版权与来源

## XiaoMi-Mic（遥控设置）

Copyright (C) 2026 AKin and XiaoMi-Mic contributors — additions and modifications.

XiaoMi-Mic 直接派生自 [SayAll / remote-mic-app](https://github.com/HD838A/remote-mic-app)，基于提交 [`bf44ce0f21bb4cfd83368aff4f02b2fc9b2209cf`](https://github.com/HD838A/remote-mic-app/tree/bf44ce0f21bb4cfd83368aff4f02b2fc9b2209cf)。本项目保留上游的蓝牙连接、音频处理、遥控器按键及 macOS 系统接入实现。

**修改声明：2026-09-19。** 本项目新增面向小米遥控器的简化设置界面、独立配置、按键映射、麦克风触发键与 Codex 听写模式，并调整权限引导、应用标识及构建签名流程。本发行版是修改后的派生作品，不是 SayAll 官方发行版。

本项目的软件代码按 **GNU General Public License version 3 only（`GPL-3.0-only`）** 发布。完整条款见 [LICENSE.md](LICENSE.md)。软件不附带任何担保，详情见许可证中的免责条款。

XiaoMi-Mic is derived directly from SayAll at the revision linked above. **Modifications dated 2026-09-19** add a simplified Xiaomi remote settings interface, separate configuration, button mapping, microphone trigger-key and Codex dictation modes, permission guidance, and application identity and build-signing changes. This is a modified distribution, not an official SayAll release. The software is distributed under GPL-3.0-only, without warranty as stated in the license.

## SayAll 与更早的来源 / Upstream attribution

Copyright (C) 2026 SayAll contributors.

SayAll 是一个 macOS 适配版本，其实现参考了 `GPL-3.0-only` 项目 [xxb26553663-star/remote-bridge-hub](https://github.com/xxb26553663-star/remote-bridge-hub)，参考提交为 `8a93f321ac71a602300c6cd77f7256fa4b63068e`。上游贡献包括 SwiftUI/AppKit 应用、CoreBluetooth 连接管理、CoreAudio 输出、IOHID 按键读取与动作注入，以及 macOS 构建、测试和发行支持。上游另提供基于 BlackHole 的 `MiRemoteV2ch.driver` 构建方案；本项目的 macOS App-only 发行包不捆绑该驱动。

SayAll is a macOS adaptation informed by remote-bridge-hub at the revision above. Its contributions include the native SwiftUI/AppKit application, CoreBluetooth lifecycle, CoreAudio output, IOHID input and action injection, and macOS build, test and distribution support. The BlackHole-derived driver offered by upstream is not bundled in this project's macOS app-only release.

各第三方项目的来源、版本、使用范围和许可见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。原有版权和许可声明继续适用于对应内容。

Third-party sources, versions, scope and licenses are listed in THIRD_PARTY_NOTICES.md. Their copyright and license notices continue to apply to the respective material.

## 项目资源与品牌 / Project assets and branding

本项目提供的 `Resources/Personal/` 图标和 `assets/images/` 界面截图、头图属于本项目发布资源；除另行注明的第三方内容外，随本项目按 `GPL-3.0-only` 提供。本发行内容不包含上游专有的 `Resources/AppIcon.png`、`Resources/AppIcon.icns`，也不包含上游的遥控器产品照片。

The icons in `Resources/Personal/` and the screenshots and header image in `assets/images/` are project assets distributed under GPL-3.0-only, except for separately identified third-party material. This distribution excludes the proprietary upstream app icons and the upstream remote-control product photo.

SayAll、小米、Apple、Codex 及其他第三方名称和商标仍归各自权利人所有。本项目不授予这些商标的使用权，也不表示受到上述项目或公司的授权、赞助或认可。

Third-party names and trademarks remain the property of their respective owners. No trademark rights or endorsement, sponsorship or affiliation are granted or implied.
