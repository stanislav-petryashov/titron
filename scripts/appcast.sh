#!/bin/bash
# Usage: appcast.sh. Builds the two files of a release: .build/Titron-<version>.dmg and .build/appcast.xml, where the installed copies find it.
# Needs the private key "titron" in the keychain of the author's Mac. Attach both files to an ordinary release v<version>: the feed is not read from a pre-release.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"; package="$root/Packages/Titron"; page="https://github.com/stanislav-petryashov/titron/releases"
"$root/scripts/dmg.sh"
version="$(plutil -extract CFBundleShortVersionString raw "$package/.build/Titron.app/Contents/Info.plist")"
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
cp "$root/.build/Titron-$version.dmg" "$work/"
"$package/.build/artifacts/titron/Sparkle/bin/generate_appcast" --account titron --download-url-prefix "$page/download/v$version/" --link "$page/tag/v$version" "$work"
# Without a key the tool writes a feed that no installed copy accepts.
grep -q 'sparkle:edSignature=' "$work/appcast.xml" || { echo "The update is not signed"; exit 1; }
cp "$work/appcast.xml" "$root/.build/"; echo "$root/.build/appcast.xml"
