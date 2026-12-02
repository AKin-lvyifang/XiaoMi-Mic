# Changelog

## v0.1.1 — 2026-12-03

- 支持用遥控器自带麦克风说话：新增 `scripts/install-mic-driver.sh`，从 SayAll 官方公证安装包中单独安装 `MiRemoteV 2ch` 驱动，支持卸载；已在 Apple 芯片 Mac + 小米蓝牙遥控器 2 Pro + 微信输入法上实测可出字。DMG 仍不捆绑驱动。
- 更换本地签名身份：从 v0.1.0 更新后，需要在系统设置中重新授权“输入监控”和“辅助功能”。

## v0.1.0 — 2026-09-19

遥控设置首次公开发布，适用于 Apple Silicon Mac 与小米蓝牙遥控器 2 Pro。

- 麦克风键可映射为 Fn、左/右 Command、右 Option，按下与松开跟随实际操作；主教程使用 Fn 搭配微信输入法。
- 可选择 Codex 语音模式，按住听写、松开结束。
- 除电源键外，常规按键可设置单击、双击与长按动作，支持快捷键、打开应用、显示桌面、调度中心、Spotlight、音量和播放控制。
- 上下键提供方向、滚动与翻页预设；方向圈按五个独立按键使用，不支持触摸滑动。
- 保存即应用，支持菜单栏后台运行、自动接管已配对遥控器与可选登录启动。
- 提供拖动应用卡片的权限引导，以及连接、权限和声音通道状态。

发布 macOS 14+ arm64 DMG；未提供 Windows/Intel 安装包。本版未经过 Apple Developer ID 签名和公证，也不捆绑遥控器虚拟音频驱动。

### English

First public release of Remote Settings for Apple Silicon Macs and Xiaomi Bluetooth Remote 2 Pro.

- Map the microphone button to Fn, Left/Right Command or Right Option, mirroring press and release. The main guide uses Fn with WeChat Input.
- Alternatively, hold the microphone button for Codex dictation and release to finish.
- Customize single, double and long presses for regular buttons except Power: shortcuts, applications, Show Desktop, Mission Control, Spotlight, volume and media controls.
- Up/Down presets support navigation, scrolling and paging. The ring acts as five buttons; touch swipes are not supported.
- Save to apply immediately, keep running in the menu bar, automatically handle the paired remote and optionally launch at login.
- Drag-and-drop app cards guide permission setup, with separate connection, permission and audio status.

Includes a macOS 14+ arm64 DMG. Windows and Intel installers are not included. This release has no Apple Developer ID signature or notarization, and does not bundle a virtual audio driver for the remote.
