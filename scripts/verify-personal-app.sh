#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUTPUT_DIR="${PERSONAL_OUTPUT_DIR:-$ROOT/dist}"
APP="${1:-$OUTPUT_DIR/遥控设置.app}"
EXPECTED_MODE="${2:-}"
[[ $# -le 2 ]] || { printf 'Usage: %s [APP_PATH] [persistent|development]\n' "$0" >&2; exit 2; }
[[ "$OUTPUT_DIR" == /* ]] || { printf 'PERSONAL_OUTPUT_DIR must be an absolute path.\n' >&2; exit 2; }
PLIST="$APP/Contents/Info.plist"
BINARY="$APP/Contents/MacOS/PersonalRemote"
fail() { printf '%s\n' "$*" >&2; exit 1; }
value() { /usr/libexec/PlistBuddy -c "Print :$1" "$PLIST"; }
[[ -f "$PLIST" && -x "$BINARY" ]] || fail 'Missing personal app bundle or executable.'
/usr/bin/plutil -lint "$PLIST"
[[ "$(value PersonalRemote)" == true ]] || fail 'App does not select the personal entrypoint.'
[[ "$(value CFBundleIdentifier)" == com.akin.PersonalRemote ]] || fail 'Unexpected app identity.'
[[ "$(value CFBundleExecutable)" == PersonalRemote ]] || fail 'Unexpected executable.'
[[ "$(value LSMinimumSystemVersion)" == 14.0 ]] || fail 'Expected macOS 14.0 deployment target.'
[[ "$(/usr/bin/lipo -archs "$BINARY")" == arm64 ]] || fail 'Expected an arm64 executable.'
/usr/bin/xcrun vtool -show-build "$BINARY" | /usr/bin/grep -Eq '^[[:space:]]*minos 14\.0$' || fail 'Unexpected Mach-O deployment target.'
MODE="$(value PersonalSigningMode)"
case "$MODE" in persistent|development) ;; *) fail 'Missing or invalid signing mode.' ;; esac
if [[ -n "$EXPECTED_MODE" && "$MODE" != "$EXPECTED_MODE" ]]; then fail 'App was built using a different signing mode.'; fi
case "$(value PersonalBuildConfiguration)" in release|debug) ;; *) fail 'Missing build configuration.' ;; esac
REVISION="$(value SourceRevision)"
[[ "$REVISION" == source-archive || "$REVISION" =~ ^[0-9a-fA-F]{40}$ ]] || fail 'Missing or invalid source revision.'
[[ -f "$APP/Contents/Resources/$(value CFBundleIconFile).icns" ]] || fail 'Missing app icon.'
for language in zh-Hans en; do
  cmp -s "$ROOT/Resources/$language.lproj/Localizable.strings" "$APP/Contents/Resources/$language.lproj/Localizable.strings" || fail "Missing or changed $language localization."
done
for license in LICENSE.md COPYRIGHT.md THIRD_PARTY_NOTICES.md; do
  cmp -s "$ROOT/$license" "$APP/Contents/Resources/$license" || fail "Missing or changed $license."
done
[[ -d "$ROOT/licenses" && -n "$(ls -A "$ROOT/licenses")" ]] || fail 'Missing source license notices.'
diff -rq "$ROOT/licenses" "$APP/Contents/Resources/licenses" || fail 'Third-party license notices are incomplete.'
[[ -d "$APP/Contents/Frameworks/Sparkle.framework" ]] || fail 'Missing linked Sparkle framework.'
/usr/bin/codesign --verify --deep --strict "$APP"
SIGNATURE="$(/usr/bin/codesign -dvv "$APP" 2>&1)"
if [[ "$MODE" == development ]]; then
  [[ "$SIGNATURE" == *"Signature=adhoc"* ]] || fail 'Development bundle is not ad-hoc signed.'
else
  [[ "$SIGNATURE" == *"Authority=PersonalRemote Local Code Signing"* ]] || fail 'Persistent signing identity is missing.'
fi
printf 'PERSONAL APP VERIFY PASS: %s (%s)\n' "$APP" "$MODE"
