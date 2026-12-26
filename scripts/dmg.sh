#!/bin/bash
# Builds .build/Titron-<version>.dmg. The signature is the self-signed one of this Mac: it keeps the audio permission between versions,
# but macOS blocks the first launch of a downloaded copy, see README.md.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"; app="$root/Packages/Titron/.build/Titron.app"
"$root/scripts/app.sh" Titron
codesign --verify --deep --strict "$app"
version="$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")"; dmg="$root/.build/Titron-$version.dmg"
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
cp -R "$app" "$work/"; ln -s /Applications "$work/Applications"
mkdir -p "$root/.build"; hdiutil create -quiet -ov -volname "Titron $version" -srcfolder "$work" -format ULFO "$dmg"
echo "$dmg"; shasum -a 256 "$dmg" | cut -d' ' -f1
