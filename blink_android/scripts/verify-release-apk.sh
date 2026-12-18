#!/usr/bin/env bash
set -euo pipefail
apk=${1:?APK path required}
expected=${2:?Expected signing certificate SHA-256 required}
sdk=${ANDROID_SDK_ROOT:-${ANDROID_HOME:-}}
[[ -d "$sdk/build-tools" && -s "$apk" ]]
tool=$(find "$sdk/build-tools" -type f -name apksigner | sort -V | tail -n1)
[[ -x "$tool" ]]
expected=$(printf '%s' "$expected" | tr -d ':[:space:]' | tr '[:upper:]' '[:lower:]')
[[ "$expected" =~ ^[0-9a-f]{64}$ ]]
details=$("$tool" verify --verbose --print-certs "$apk")
printf '%s\n' "$details"
# Older build-tools report "Signer #1"; newer versions prefix the signature scheme.
# Require exactly one signer and every reported certificate to match our pinned digest.
actual=$(printf '%s\n' "$details" | awk '/^(Signer #[0-9]+|V[0-9]+(\.[0-9]+)? Signer( #[0-9]+)?:?) certificate SHA-256 digest: / { print $NF }' | tr '[:upper:]' '[:lower:]' | sort -u)
[[ "$actual" == "$expected" ]] && grep -qx 'Number of signers: 1' <<< "$details" || { echo 'Unexpected APK signing certificate or signer count' >&2; exit 1; }
badging=$("$(dirname "$tool")/aapt" dump badging "$apk")
grep -q "^package: name='com.techinxa.blink_android'" <<< "$badging"
grep -q "^application-label:'Blink'" <<< "$badging"
if grep -q '^application-debuggable' <<< "$badging"; then
  echo 'Refusing a debuggable APK' >&2; exit 1
fi
echo 'Blink APK signature, package, application label and non-debuggable status verified.'
