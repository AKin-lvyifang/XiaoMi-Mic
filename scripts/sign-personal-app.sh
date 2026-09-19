#!/usr/bin/env bash
# Local development identity only. This script never changes certificate trust or TCC.
set +x
set -euo pipefail
umask 077

SIGNING_DIR="$HOME/Library/Application Support/PersonalRemote/Signing"
KEYCHAIN="$SIGNING_DIR/personal-remote.keychain-db"
PASSWORD_FILE="$SIGNING_DIR/keychain-password"
PRIVATE_KEY="$SIGNING_DIR/private-key.pem"
CERTIFICATE="$SIGNING_DIR/signing-certificate.pem"
FINGERPRINT_FILE="$SIGNING_DIR/certificate-sha1"
IDENTITY_NAME="PersonalRemote Local Code Signing"
EXPECTED_BUNDLE_ID="com.akin.PersonalRemote"
KEYCHAIN_UNLOCKED=0
RESTORE_SEARCH_LIST=0
ORIGINAL_KEYCHAINS=()
BOOTSTRAP_DIR=""

cleanup() {
  if [[ "$RESTORE_SEARCH_LIST" == 1 ]]; then
    /usr/bin/security list-keychains -d user -s "${ORIGINAL_KEYCHAINS[@]}" >/dev/null
  fi
  if [[ "$KEYCHAIN_UNLOCKED" == 1 ]]; then
    /usr/bin/security lock-keychain "$KEYCHAIN" >/dev/null 2>&1 || true
  fi
  if [[ -n "$BOOTSTRAP_DIR" ]]; then rm -rf "$BOOTSTRAP_DIR"; fi
}
trap cleanup EXIT

fail() { printf '%s\n' "$*" >&2; exit 78; }

fingerprint() {
  /usr/bin/openssl x509 -in "$CERTIFICATE" -noout -fingerprint -sha1 |
    /usr/bin/awk -F= '{gsub(/:/, "", $2); print toupper($2)}'
}

unlock_identity() {
  local keychain_password
  IFS= read -r keychain_password < "$PASSWORD_FILE"
  /usr/bin/security unlock-keychain -p "$keychain_password" "$KEYCHAIN" >/dev/null
  KEYCHAIN_UNLOCKED=1
  unset keychain_password
}

prepare_identity() {
  [[ ! -L "$SIGNING_DIR" ]] || fail "Refusing a symlinked signing directory."
  mkdir -p "$SIGNING_DIR"
  chmod 700 "$SIGNING_DIR"
  if [[ ! -e "$KEYCHAIN" && ! -e "$PRIVATE_KEY" && ! -e "$CERTIFICATE" && ! -e "$PASSWORD_FILE" && ! -e "$FINGERPRINT_FILE" ]]; then
    BOOTSTRAP_DIR="$(mktemp -d "$SIGNING_DIR/.bootstrap.XXXXXX")"
    /usr/bin/openssl rand -hex 32 > "$PASSWORD_FILE"
    local keychain_password entry
    IFS= read -r keychain_password < "$PASSWORD_FILE"
    while IFS= read -r entry; do
      [[ -n "$entry" ]] && ORIGINAL_KEYCHAINS+=("$entry")
    done < <(/usr/bin/security list-keychains -d user | /usr/bin/sed -E 's/^[[:space:]]*"//; s/"[[:space:]]*$//')
    RESTORE_SEARCH_LIST=1
    /usr/bin/security create-keychain -p "$keychain_password" "$KEYCHAIN" >/dev/null
    /usr/bin/security list-keychains -d user -s "${ORIGINAL_KEYCHAINS[@]}" >/dev/null
    RESTORE_SEARCH_LIST=0
    /usr/bin/security set-keychain-settings -lut 300 "$KEYCHAIN"
    unlock_identity
    cat > "$BOOTSTRAP_DIR/certificate.cnf" <<'EOF'
[req]
prompt = no
distinguished_name = dn
x509_extensions = signing
[dn]
CN = PersonalRemote Local Code Signing
O = PersonalRemote Local Development
[signing]
basicConstraints = critical,CA:FALSE
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
subjectKeyIdentifier = hash
EOF
    /usr/bin/openssl req -new -x509 -newkey rsa:2048 -sha256 -days 3650 \
      -passout "file:$PASSWORD_FILE" -keyout "$PRIVATE_KEY" -out "$CERTIFICATE" \
      -config "$BOOTSTRAP_DIR/certificate.cnf" 2>/dev/null
    # OpenSSL reads two lines when passin and passout use the same file.
    cp "$PASSWORD_FILE" "$BOOTSTRAP_DIR/pkcs12-password"
    /usr/bin/openssl pkcs12 -export -inkey "$PRIVATE_KEY" -passin "file:$PASSWORD_FILE" \
      -in "$CERTIFICATE" -name "$IDENTITY_NAME" \
      -passout "file:$BOOTSTRAP_DIR/pkcs12-password" -out "$BOOTSTRAP_DIR/identity.p12"
    /usr/bin/security import "$BOOTSTRAP_DIR/identity.p12" -k "$KEYCHAIN" \
      -f pkcs12 -P "$keychain_password" -T /usr/bin/codesign >/dev/null
    /usr/bin/security set-key-partition-list -S apple-tool:,apple: -s \
      -k "$keychain_password" "$KEYCHAIN" >/dev/null
    unset keychain_password
    fingerprint > "$FINGERPRINT_FILE"
  fi
  local item
  for item in "$KEYCHAIN" "$PASSWORD_FILE" "$PRIVATE_KEY" "$CERTIFICATE" "$FINGERPRINT_FILE"; do
    [[ -f "$item" && ! -L "$item" && -s "$item" ]] ||
      fail "Signing material is incomplete. Restore the existing identity; it will not be silently replaced."
    chmod 600 "$item"
  done
  FINGERPRINT="$(fingerprint)"
  [[ "$FINGERPRINT" =~ ^[0-9A-F]{40}$ ]] || fail "Invalid certificate fingerprint."
  [[ "$FINGERPRINT" == "$(cat "$FINGERPRINT_FILE")" ]] ||
    fail "The certificate does not match the pinned signing identity."
  /usr/bin/openssl x509 -in "$CERTIFICATE" -checkend 86400 -noout >/dev/null ||
    fail "The local signing certificate needs explicit renewal; identity will not be rotated automatically."
}

check_identity() {
  unlock_identity
  local identities
  identities="$(/usr/bin/security find-identity -v -p codesigning "$KEYCHAIN")"
  case "$identities" in
    *"$FINGERPRINT"*) ;;
    *) fail "Local signing identity is not trusted for code signing. Review scripts/sign-personal-app.sh --print-trust-command with the user. No trust change or ad-hoc fallback was performed." ;;
  esac
}

include_identity_in_search_list() {
  local entry
  ORIGINAL_KEYCHAINS=()
  while IFS= read -r entry; do
    [[ -n "$entry" ]] && ORIGINAL_KEYCHAINS+=("$entry")
  done < <(/usr/bin/security list-keychains -d user | /usr/bin/sed -E 's/^[[:space:]]*"//; s/"[[:space:]]*$//')
  for entry in "${ORIGINAL_KEYCHAINS[@]}"; do
    [[ "$entry" == "$KEYCHAIN" ]] && return
  done
  # codesign also consults the user search list, even with an explicit --keychain.
  # Include this identity only for signing; cleanup restores the original order.
  RESTORE_SEARCH_LIST=1
  /usr/bin/security list-keychains -d user -s "${ORIGINAL_KEYCHAINS[@]}" "$KEYCHAIN"
}

[[ $# == 1 ]] || { printf 'Usage: %s --prepare|--check|--print-trust-command|APP_PATH\n' "$0" >&2; exit 2; }
# Checking or using an identity must not silently create a new one.
if [[ "$1" != "--prepare" ]]; then
  for item in "$KEYCHAIN" "$PASSWORD_FILE" "$PRIVATE_KEY" "$CERTIFICATE" "$FINGERPRINT_FILE"; do
    [[ -f "$item" && ! -L "$item" && -s "$item" ]] ||
      fail "Persistent signing identity is unavailable. Use build-personal-app.sh --development for a local ad-hoc build. Existing signing material will not be replaced."
  done
fi
prepare_identity
case "$1" in
  --prepare)
    printf 'Prepared local signing certificate: %s\nNo certificate trust was changed.\n' "$FINGERPRINT"
    ;;
  --check)
    check_identity
    printf 'Local code-signing identity ready: %s\n' "$FINGERPRINT"
    ;;
  --print-trust-command)
    printf 'Requires explicit user approval: user-domain trust for this certificate, codeSign policy only.\n'
    printf 'Certificate SHA-1: %s\n' "$FINGERPRINT"
    printf '%q ' /usr/bin/security add-trusted-cert -r trustRoot -p codeSign -k "$KEYCHAIN" "$CERTIFICATE"
    printf '\n'
    ;;
  --*) fail "Unknown signing option." ;;
  *)
    APP="$1"
    [[ -d "$APP/Contents" && ! -L "$APP" ]] || fail "Expected an app bundle."
    BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")"
    [[ "$BUNDLE_ID" == "$EXPECTED_BUNDLE_ID" ]] || fail "This signing identity is restricted to $EXPECTED_BUNDLE_ID."
    check_identity
    include_identity_in_search_list
    REQUIREMENT="identifier \"$BUNDLE_ID\" and certificate leaf = H\"$FINGERPRINT\""
    # Preserve valid third-party nested signatures; never apply the app's DR to a framework.
    /usr/bin/codesign --force --sign "$FINGERPRINT" --keychain "$KEYCHAIN" --timestamp=none \
      --requirements "=designated => $REQUIREMENT" "$APP"
    /usr/bin/codesign --verify --deep --strict --test-requirement "=$REQUIREMENT" "$APP"
    printf 'Verified persistent local signature: %s (%s)\n' "$BUNDLE_ID" "$FINGERPRINT"
    ;;
esac
