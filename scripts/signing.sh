#!/bin/bash
# Makes the self-signed certificate that app.sh signs the builds with, so macOS keeps the audio permission between builds.
# It lives in its own keychain in the project, is not trusted by the system and is good for this Mac only.
set -euo pipefail
folder="$(cd "$(dirname "$0")/.." && pwd)/.signing"; keychain="$folder/dev.keychain-db"
[ -f "$keychain" ] && exit 0
mkdir -p "$folder"; chmod 700 "$folder"; work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
password="$(openssl rand -hex 16)"; (umask 077; echo "$password" > "$folder/password")
/usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -subj "/CN=Titron Development" -keyout "$work/key.pem" -out "$work/cert.pem" \
    -addext "keyUsage=critical,digitalSignature" -addext "extendedKeyUsage=critical,codeSigning" 2>/dev/null
/usr/bin/openssl pkcs12 -export -inkey "$work/key.pem" -in "$work/cert.pem" -out "$work/id.p12" -passout "pass:$password"
security create-keychain -p "$password" "$keychain"
security set-keychain-settings "$keychain"
security import "$work/id.p12" -k "$keychain" -P "$password" -T /usr/bin/codesign >/dev/null
security set-key-partition-list -S apple-tool:,apple: -s -k "$password" "$keychain" >/dev/null
