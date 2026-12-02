# 从源码构建 XiaoMi-Mic

以下命令在源码根目录运行，默认生成 Apple Silicon 版 `dist/遥控设置.app`。目标运行系统为 macOS 14 或更新版本；构建环境需要 Swift 6.2 或更新版本、macOS SDK 和 Xcode 命令行工具。首次编译需要联网下载已记录在 `Package.resolved` 中的 Sparkle 依赖。

## 本地开发构建

```bash
swift --version
xcrun --find swift
scripts/build-personal-app.sh --development
```

脚本默认使用 release 优化，固定编译 arm64，打包个人界面、中文与英文共享文案、Sparkle framework 和所有许可文件。输出 `PERSONAL APP VERIFY PASS` 后，可以打开 `dist/遥控设置.app`。请先退出其他位置正在运行的同名应用。

`--development` 明确使用 ad-hoc 签名：不需要作者的证书，也不访问本地持久签名材料。重新编译或从发布版切换到开发版后，macOS 可能要求重新授予辅助功能、输入监控等权限。如果旧授权不再识别，请在系统设置中移除旧应用条目，再添加本次构建的 App；构建脚本不会替你重置权限。

需要调试符号时可使用：

```bash
PERSONAL_BUILD_CONFIGURATION=debug scripts/build-personal-app.sh --development
```

release 包会在签名前对主程序执行 `strip -S`，去掉调试符号及其中的构建路径；SwiftPM 原始产物保留在 `.build/`。不要直接用 `swift run RemoteMic` 验证个人界面：个人入口由 App 内的 `Info.plist` 选择，裸可执行文件会进入共享的上游入口。

GitHub 下载的 Source code 压缩包不需要 `.git`。脚本将 `SourceRevision` 记为 `source-archive`；如已知对应的完整 Git 提交号，可通过 `SOURCE_REVISION` 环境变量提供 40 位 SHA。Git checkout 默认记录本仓库的完整 HEAD，不读取外层仓库的提交号。

## 同步目录中的源码

iCloud 或其他同步目录可能自动给 App 添加 Finder 元数据，导致严格签名校验报出 `resource fork, Finder information, or similar detritus not allowed`。此时把产物输出到普通本地目录，源码可以继续留在原处：

```bash
export PERSONAL_OUTPUT_DIR="$HOME/Library/Caches/XiaoMi-Mic/build"
scripts/build-personal-app.sh --development
scripts/build-personal-dmg.sh --development --skip-build
scripts/verify-personal-app.sh
```

`PERSONAL_OUTPUT_DIR` 必须是绝对路径。请在同一个终端中运行这几步，或在每一步设置相同值。App、DMG、校验文件和旧产物备份都会进入该目录；验证脚本未指定 App 路径时也读取它。未设置时仍使用源码根目录下的 `dist/`。以下示例路径均按默认目录书写；使用自定义目录时，替换为实际输出位置。签名和严格校验规则保持不变。

## 测试与 DMG

```bash
swift test --disable-keychain
scripts/build-personal-dmg.sh --development
```

DMG 脚本会生成 release App，随后生成 `dist/XiaoMi-Mic-v0.1.1-macos-arm64-development.dmg` 和同名 `.sha256` 文件。已经有同一签名模式的 release App 时，可加 `--skip-build` 复用它。

DMG 顶层只有 `遥控设置.app`、指向 `/Applications` 的链接和安装说明。脚本验证 App 的个人入口、arm64 架构、macOS 14 目标、嵌套签名与许可文件，再用 `hdiutil verify` 验证磁盘映像。构建过程只替换所选输出目录中的产物，旧产物留在该目录下的 `previous-personal-app/` 或 `previous-personal-dmg/`，不会覆盖已安装的 App。

也可以单独检查产物：

```bash
scripts/verify-personal-app.sh "dist/遥控设置.app" development
hdiutil verify "dist/XiaoMi-Mic-v0.1.1-macos-arm64-development.dmg"
```

自动测试覆盖配置保存、按键映射、按下与松开、音频状态及异常恢复。遥控器连接、微信输入法实际出字、Codex 听写、登录启动和音频驱动仍需在真实环境中验证。可选的上游硬件模拟包与 Apple Watch 扩展未包含在普通公开构建中，相关条件测试不代表已运行。

本源码保留共享核心的运行逻辑测试。上游官方 CI、更新通道、下载介绍、私有组件打包和上游引导截图的静态检查已按独立产品范围调整；个人 App 的入口标记、身份和图标由 `PersonalPackagingTests` 检查，真实包内容由上述验证脚本检查。

## 维护者的持久签名构建

默认构建使用作者已有的持久本地签名身份。身份必须事先存在且可用于代码签名；缺失时脚本停止，不会自动生成替代身份或退回 ad-hoc。公开源码中不包含私钥、证书密码或钥匙串。

```bash
scripts/build-personal-app.sh
scripts/build-personal-dmg.sh --skip-build
```

对应发布文件为 `dist/XiaoMi-Mic-v0.1.1-macos-arm64.dmg`。正式发布应从已提交的源码构建，核对 App 内 `SourceRevision` 与该提交的完整 SHA 一致，再分发对应源码和 DMG。

本地持久签名保持更新前后的身份一致，但不等同于 Apple Developer ID 或 Apple 公证。当前脚本不执行公证、不改变证书信任、不修改系统隐私权限，也不安装音频驱动。遥控器收音需运行 `scripts/install-mic-driver.sh` 安装 `MiRemoteV 2ch`，并在接收应用中选择它；仅构建成功不能证明这条声音链路已经可用。
