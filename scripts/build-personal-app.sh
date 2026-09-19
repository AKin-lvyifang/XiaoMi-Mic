#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUTPUT_DIR="${PERSONAL_OUTPUT_DIR:-$ROOT/dist}"
cd "$ROOT"

SIGNING_MODE=persistent
case "${1:-}" in
  --development) SIGNING_MODE=development ;;
  --persistent|"") ;;
  --help|-h)
    printf 'Usage: %s [--persistent|--development]\n' "$0"
    printf 'Default: reuse the existing trusted local identity. --development explicitly uses ad-hoc signing.\n'
    exit 0 ;;
  *) printf 'Unknown argument: %s\n' "$1" >&2; exit 2 ;;
esac
[[ $# -le 1 ]] || { printf 'Expected at most one argument.\n' >&2; exit 2; }
CONFIGURATION="${PERSONAL_BUILD_CONFIGURATION:-release}"
case "$CONFIGURATION" in
  release) ;;
  debug) [[ "$SIGNING_MODE" == development ]] || { printf 'Debug builds require --development.\n' >&2; exit 2; } ;;
  *) printf 'Unsupported build configuration: %s\n' "$CONFIGURATION" >&2; exit 2 ;;
esac

[[ "$OUTPUT_DIR" == /* ]] || { printf 'PERSONAL_OUTPUT_DIR must be an absolute path.\n' >&2; exit 2; }

# This product deliberately uses only the public compatibility modules.
unset SAYALL_AI_PACKAGE_PATH SAYALL_MAC_REMOTE_PACKAGE_PATH SAYALL_SIRI_REMOTE_PACKAGE_PATH SAYALL_ENABLE_SIRI_REMOTE SAYALL_CHROMECASE_PACKAGE_PATH SAYALL_COMBINATION_ACTIONS_PATH SAYALL_BUTTON_PROFILES_PACKAGE_PATH SAYALL_MEMBERSHIP_PACKAGE_PATH SAYALL_PRIVATE_ARTIFACT_PACKAGE_PATH REMOTE_MIC_HARDWARE_SIMULATION_PATH
export MACOSX_DEPLOYMENT_TARGET=14.0
for license in LICENSE.md COPYRIGHT.md THIRD_PARTY_NOTICES.md; do
  [[ -s "$ROOT/$license" ]] || { printf 'Missing license: %s\n' "$license" >&2; exit 1; }
done
[[ -d "$ROOT/licenses" && -n "$(ls -A "$ROOT/licenses")" ]] || { printf 'Missing third-party licenses directory.\n' >&2; exit 1; }
# Archives work without Git; never stamp an enclosing repository's revision.
REVISION="${SOURCE_REVISION:-}"
if [[ -z "$REVISION" ]]; then
  if [[ "$(git rev-parse --show-toplevel 2>/dev/null || true)" == "$ROOT" ]]; then
    REVISION="$(git rev-parse HEAD)"
  else
    REVISION=source-archive
  fi
fi
[[ "$REVISION" == source-archive || "$REVISION" =~ ^[0-9a-fA-F]{40}$ ]] || { printf 'SOURCE_REVISION must be a full Git SHA or source-archive.\n' >&2; exit 2; }
if [[ "$SIGNING_MODE" == persistent ]]; then
  "$ROOT/scripts/sign-personal-app.sh" --check
fi

BUILD_OPTIONS=(--disable-keychain --triple arm64-apple-macosx14.0 -c "$CONFIGURATION")
swift build "${BUILD_OPTIONS[@]}" --product RemoteMic
BIN="$(swift build "${BUILD_OPTIONS[@]}" --show-bin-path)"
APP="$OUTPUT_DIR/遥控设置.app"
# File Provider folders can recreate Finder metadata; sign in a temporary directory.
STAGING_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/personal-remote-build.XXXXXX")"
STAGING="$STAGING_ROOT/遥控设置.app"
DELIVERY_ROOT=""
cleanup() {
  rm -rf "$STAGING_ROOT"
  if [[ -n "$DELIVERY_ROOT" ]]; then rm -rf "$DELIVERY_ROOT"; fi
}
trap cleanup EXIT
mkdir -p "$STAGING/Contents/MacOS" "$STAGING/Contents/Resources" "$STAGING/Contents/Frameworks"
cp -X "$BIN/RemoteMic" "$STAGING/Contents/MacOS/PersonalRemote"
cp -X Resources/Personal/Info.plist "$STAGING/Contents/Info.plist"
/usr/bin/plutil -replace PersonalSigningMode -string "$SIGNING_MODE" "$STAGING/Contents/Info.plist"
/usr/bin/plutil -replace PersonalBuildConfiguration -string "$CONFIGURATION" "$STAGING/Contents/Info.plist"
/usr/bin/plutil -replace SourceRevision -string "$REVISION" "$STAGING/Contents/Info.plist"
for language in zh-Hans en; do
  mkdir -p "$STAGING/Contents/Resources/$language.lproj"
  cp -X "Resources/$language.lproj/Localizable.strings" "$STAGING/Contents/Resources/$language.lproj/"
done
cp -X LICENSE.md COPYRIGHT.md THIRD_PARTY_NOTICES.md "$STAGING/Contents/Resources/"
ditto --norsrc --noextattr --noqtn --noacl licenses "$STAGING/Contents/Resources/licenses"
cp -X Resources/Personal/personal-remote.icns "$STAGING/Contents/Resources/"
# The shared module links Sparkle; the personal entrypoint never initializes an updater.
SPARKLE="$ROOT/.build/artifacts/sparkle/Sparkle/Sparkle.xcframework/macos-arm64_x86_64/Sparkle.framework"
ditto --norsrc --noextattr --noqtn --noacl "$SPARKLE" "$STAGING/Contents/Frameworks/Sparkle.framework"
install_name_tool -add_rpath @executable_path/../Frameworks "$STAGING/Contents/MacOS/PersonalRemote"
if [[ "$CONFIGURATION" == release ]]; then
  # Strip the copy, retaining SwiftPM's products for debugging and incremental builds.
  /usr/bin/strip -S "$STAGING/Contents/MacOS/PersonalRemote"
fi
xattr -cr "$STAGING"
if [[ "$SIGNING_MODE" == development ]]; then
  /usr/bin/codesign --force --sign - --timestamp=none "$STAGING"
else
  "$ROOT/scripts/sign-personal-app.sh" "$STAGING"
fi
"$ROOT/scripts/verify-personal-app.sh" "$STAGING" "$SIGNING_MODE"

# Finish and verify the copy before replacing only the selected build output.
mkdir -p "$OUTPUT_DIR"
DELIVERY_ROOT="$(mktemp -d "$OUTPUT_DIR/.personal-app-delivery.XXXXXX")"
DELIVERY_APP="$DELIVERY_ROOT/遥控设置.app"
ditto --norsrc --noextattr --noqtn --noacl "$STAGING" "$DELIVERY_APP"
"$ROOT/scripts/verify-personal-app.sh" "$DELIVERY_APP" "$SIGNING_MODE"
BACKUP=""
if [[ -e "$APP" ]]; then
  mkdir -p "$OUTPUT_DIR/previous-personal-app"
  BACKUP="$OUTPUT_DIR/previous-personal-app/遥控设置-$(date +%Y%m%d-%H%M%S)-${STAGING_ROOT##*.}.app"
  mv "$APP" "$BACKUP"
fi
if ! mv "$DELIVERY_APP" "$APP"; then
  if [[ -n "$BACKUP" && ! -e "$APP" ]]; then mv "$BACKUP" "$APP"; fi
  exit 1
fi
printf 'APP: %s\nSIGNING MODE: %s\nSOURCE: %s\n' "$APP" "$SIGNING_MODE" "$REVISION"
