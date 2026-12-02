#!/usr/bin/env bash
# Install (or remove) the MiRemoteV 2ch virtual microphone used for remote-mic audio.
# The driver is taken from the official, notarized SayAll installer; SayAll.app itself is not installed.
set -euo pipefail

SAYALL_VERSION=1.9.21
DMG_NAME="Remote-Mic-$SAYALL_VERSION.dmg"
DMG_URL="https://github.com/HD838A/remote-mic-app/releases/download/v$SAYALL_VERSION/$DMG_NAME"
DMG_SHA256=1f174fae61f02b9e1984611d0ad9fecc6521891b0793ac25382029ff9e33aef8
TEAM_ID=L3QHLDRPAY
BUNDLE_ID=com.hd838a.MiRemoteV2ch
DEST=/Library/Audio/Plug-Ins/HAL/MiRemoteV2ch.driver

say() { printf '%s\n' "$*"; }
fail() { printf '%s\n' "$*" >&2; exit 1; }
bundle_id() { /usr/bin/plutil -extract CFBundleIdentifier raw -o - "$1/Contents/Info.plist" 2>/dev/null || true; }
bundle_version() { /usr/bin/plutil -extract CFBundleVersion raw -o - "$1/Contents/Info.plist" 2>/dev/null || true; }
team_of() { /usr/bin/codesign -dv "$1" 2>&1 | /usr/bin/sed -n 's/^TeamIdentifier=//p'; }

if [[ "${1:-}" == --uninstall ]]; then
  [[ -e "$DEST" ]] || { say '未安装 MiRemoteV 2ch，无需卸载。'; exit 0; }
  [[ "$(bundle_id "$DEST")" == "$BUNDLE_ID" ]] || fail "$DEST 不是 MiRemoteV 2ch，已停止。"
  say '需要管理员密码以移除驱动。'
  sudo /bin/rm -rf "$DEST"
  sudo /usr/bin/killall coreaudiod || true
  say '已卸载 MiRemoteV 2ch。'
  exit 0
fi
[[ $# -eq 0 ]] || fail "用法：$0 [--uninstall]"

[[ "$(/usr/bin/uname -m)" == arm64 ]] || fail '仅支持 Apple 芯片 Mac。'
[[ "$(/usr/bin/sw_vers -productVersion | /usr/bin/cut -d. -f1)" -ge 14 ]] || fail '需要 macOS 14 或更高版本。'
if [[ -e "$DEST" && "$(bundle_id "$DEST")" != "$BUNDLE_ID" ]]; then
  fail "$DEST 已被其他软件占用，为避免覆盖已停止。"
fi

WORK="$(/usr/bin/mktemp -d)"
MOUNT="$WORK/mount"
cleanup() {
  /usr/bin/hdiutil detach "$MOUNT" -quiet 2>/dev/null || true
  /bin/rm -rf "$WORK"
}
trap cleanup EXIT

say "下载 SayAll $SAYALL_VERSION 官方安装包…"
/usr/bin/curl -fL --progress-bar -o "$WORK/$DMG_NAME" "$DMG_URL"
[[ "$(/usr/bin/shasum -a 256 "$WORK/$DMG_NAME" | /usr/bin/cut -d' ' -f1)" == "$DMG_SHA256" ]] || fail '安装包校验值不符，已停止。'

/bin/mkdir "$MOUNT"
/usr/bin/hdiutil attach -nobrowse -readonly -mountpoint "$MOUNT" "$WORK/$DMG_NAME" -quiet
PKG="$(/usr/bin/find "$MOUNT" -maxdepth 1 -name '*.pkg' | /usr/bin/head -1)"
[[ -n "$PKG" ]] || fail '安装包内缺少 pkg。'
/usr/sbin/spctl -a -t install "$PKG" 2>/dev/null || fail '安装包未通过 Apple 公证检查。'
/usr/sbin/pkgutil --check-signature "$PKG" | /usr/bin/grep -q "($TEAM_ID)" || fail '安装包签名者不符。'

/usr/sbin/pkgutil --expand "$PKG" "$WORK/expanded"
/bin/mkdir "$WORK/payload"
(cd "$WORK/payload" && /usr/bin/gunzip -dc "$WORK/expanded/RemoteMicComponent.pkg/Payload" | /usr/bin/cpio -i --quiet)
DRIVER="$WORK/payload/Library/Application Support/RemoteMic/Installer/MiRemoteV2ch.driver"
[[ "$(bundle_id "$DRIVER")" == "$BUNDLE_ID" ]] || fail '安装包内未找到 MiRemoteV 2ch。'
/usr/bin/codesign --verify --deep --strict "$DRIVER" || fail '驱动签名无效。'
[[ "$(team_of "$DRIVER")" == "$TEAM_ID" ]] || fail '驱动签名者不符。'

if [[ -e "$DEST" && "$(bundle_version "$DEST")" == "$(bundle_version "$DRIVER")" ]] && \
   /usr/bin/codesign --verify --deep --strict "$DEST" 2>/dev/null; then
  say '已安装相同版本的 MiRemoteV 2ch，无需重复安装。'
  exit 0
fi

say '需要管理员密码以安装驱动。'
sudo /bin/rm -rf "$DEST"
sudo /usr/bin/ditto --norsrc --noextattr --noqtn --noacl "$DRIVER" "$DEST"
sudo /usr/sbin/chown -R root:wheel "$DEST"
sudo /bin/chmod -R go-w "$DEST"
sudo /usr/bin/codesign --verify --deep --strict "$DEST"
sudo /usr/bin/killall coreaudiod || true
say '已安装 MiRemoteV 2ch。重新打开“遥控设置”，并在输入法中把麦克风选为 MiRemoteV 2ch。'
