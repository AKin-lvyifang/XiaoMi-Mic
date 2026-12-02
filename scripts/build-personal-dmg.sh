#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUTPUT_DIR="${PERSONAL_OUTPUT_DIR:-$ROOT/dist}"
SIGNING_MODE=persistent
SKIP_BUILD=0
for argument in "$@"; do
  case "$argument" in
    --development) SIGNING_MODE=development ;;
    --persistent) SIGNING_MODE=persistent ;;
    --skip-build) SKIP_BUILD=1 ;;
    --help|-h)
      printf 'Usage: %s [--persistent|--development] [--skip-build]\n' "$0"
      exit 0 ;;
    *) printf 'Unknown argument: %s\n' "$argument" >&2; exit 2 ;;
  esac
done
[[ "$OUTPUT_DIR" == /* ]] || { printf 'PERSONAL_OUTPUT_DIR must be an absolute path.\n' >&2; exit 2; }
APP="$OUTPUT_DIR/遥控设置.app"
if [[ "$SKIP_BUILD" == 0 ]]; then
  PERSONAL_BUILD_CONFIGURATION=release "$ROOT/scripts/build-personal-app.sh" "--$SIGNING_MODE"
fi
"$ROOT/scripts/verify-personal-app.sh" "$APP" "$SIGNING_MODE"
PLIST="$APP/Contents/Info.plist"
[[ "$(/usr/libexec/PlistBuddy -c 'Print :PersonalBuildConfiguration' "$PLIST")" == release ]] || { printf 'DMG packaging requires a release build.\n' >&2; exit 1; }
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$PLIST")"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { printf 'Invalid release version.\n' >&2; exit 1; }
DMG_NAME="XiaoMi-Mic-v$VERSION-macos-arm64"
if [[ "$SIGNING_MODE" == development ]]; then DMG_NAME="$DMG_NAME-development"; fi
DMG="$OUTPUT_DIR/$DMG_NAME.dmg"
WORK_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/personal-remote-dmg.XXXXXX")"
STAGING="$WORK_ROOT/content"
cleanup() { rm -rf "$WORK_ROOT"; }
trap cleanup EXIT
mkdir -p "$STAGING"
ditto --norsrc --noextattr --noqtn --noacl "$APP" "$STAGING/遥控设置.app"
"$ROOT/scripts/verify-personal-app.sh" "$STAGING/遥控设置.app" "$SIGNING_MODE"
ln -s /Applications "$STAGING/Applications"
cat > "$STAGING/安装说明.txt" <<'EOF'
XiaoMi-Mic · 遥控设置

适用 Apple Silicon Mac，macOS 14 或更新版本。

1. 将“遥控设置.app”拖到 Applications，再从“应用程序”打开。
2. 在 Mac 蓝牙设置中配对小米遥控器。
3. 按应用提示授予蓝牙、输入监控及辅助功能权限，再保存按键映射。

使用微信输入法语音：
先确认电脑上的 Fn 键可以唤起微信输入法语音，再在“遥控设置”中选择
“麦克风键用途 → 映射按键 → Fn”，点击保存。按住遥控器麦克风键说话，
松开结束。可以先使用电脑麦克风，无需安装额外音频驱动。

如需通过遥控器自带麦克风收音，在“终端”运行下面这行安装 MiRemoteV 2ch，
再在微信输入法中把麦克风选为 MiRemoteV 2ch：
curl -fsSL https://raw.githubusercontent.com/AKin-lvyifang/XiaoMi-Mic/main/scripts/install-mic-driver.sh | bash
此磁盘映像本身不包含音频驱动，也不会替你修改系统权限。

本版本使用本地签名，未经过 Apple 公证。macOS 如阻止打开，可在系统设置
“隐私与安全性”中查看该应用的提示并决定是否打开；无需关闭系统安全功能。

更新前退出正在运行的“遥控设置”。配置保存在用户目录，替换 App 不会清空配置。
卸载时先退出应用，再将 App 移到废纸篓。
EOF
if [[ "$SIGNING_MODE" == development ]]; then
  printf '\n这是使用 ad-hoc 签名的开发构建。重新编译或切换签名后，系统可能要求重新授权。\n' >> "$STAGING/安装说明.txt"
fi
/usr/bin/hdiutil create -volname "XiaoMi-Mic $VERSION" -srcfolder "$STAGING" -fs HFS+ -format UDZO "$WORK_ROOT/$DMG_NAME.dmg"
/usr/bin/hdiutil verify "$WORK_ROOT/$DMG_NAME.dmg"
BACKUP=""
if [[ -e "$DMG" ]]; then
  mkdir -p "$OUTPUT_DIR/previous-personal-dmg"
  BACKUP="$OUTPUT_DIR/previous-personal-dmg/$DMG_NAME-$(date +%Y%m%d-%H%M%S)-${WORK_ROOT##*.}.dmg"
  mv "$DMG" "$BACKUP"
fi
if ! mv "$WORK_ROOT/$DMG_NAME.dmg" "$DMG"; then
  if [[ -n "$BACKUP" && ! -e "$DMG" ]]; then mv "$BACKUP" "$DMG"; fi
  exit 1
fi
(cd "$OUTPUT_DIR" && /usr/bin/shasum -a 256 "$DMG_NAME.dmg" > "$DMG_NAME.dmg.sha256")
printf 'DMG: %s\nSHA256: %s.sha256\n' "$DMG" "$DMG"
