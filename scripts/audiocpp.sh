#!/bin/bash
# Puts audio.cpp into Packages/Titron/Frameworks. Needed once before the first build; app.sh calls it.
# The release has a bare library for the Mac, and SwiftPM takes only a framework, so this wraps it.
set -euo pipefail
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
version=0.9.9 sha256=8c32913588233c2d99c055dc8c2630b27dd4166bf9dcdc0a6cf3263910f9597d
frameworks="$(cd "$(dirname "$0")/.." && pwd)/Packages/Titron/Frameworks"
[ "$(cat "$frameworks/audiocpp.version" 2>/dev/null)" = "$version" ] && exit 0
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
curl -fL --retry 3 -o "$work/release.tar.gz" "https://github.com/0xShug0/audio.cpp/releases/download/v$version/audio-v$version-lib-macos-arm64-metal.tar.gz"
echo "$sha256  $work/release.tar.gz" | shasum -a 256 -c -
mkdir "$work/release"; tar xzf "$work/release.tar.gz" -C "$work/release"
framework="$work/audiocpp.framework"; inside="$framework/Versions/A"
mkdir -p "$inside/Headers" "$inside/Modules" "$inside/Resources"
cp -L "$work/release/libs/libaudiocpp.dylib" "$inside/audiocpp"; cp "$work/release/include/audiocpp.h" "$inside/Headers/"; cp "$work/release/LICENSE" "$inside/Resources/"
echo 'framework module audiocpp { header "audiocpp.h" export * }' > "$inside/Modules/module.modulemap"
cat > "$inside/Resources/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>dev.titron.audiocpp</string>
<key>CFBundleName</key><string>audiocpp</string>
<key>CFBundleExecutable</key><string>audiocpp</string>
<key>CFBundlePackageType</key><string>FMWK</string>
<key>CFBundleShortVersionString</key><string>$version</string>
<key>CFBundleVersion</key><string>$version</string>
<key>LSMinimumSystemVersion</key><string>13.3</string>
</dict></plist>
P
ln -s A "$framework/Versions/Current"
for item in audiocpp Headers Modules Resources; do ln -s "Versions/Current/$item" "$framework/$item"; done
strip -x "$inside/audiocpp" 2>/dev/null
install_name_tool -id @rpath/audiocpp.framework/Versions/A/audiocpp "$inside/audiocpp" 2>/dev/null
codesign --force --sign - "$framework"
rm -rf "$frameworks/audiocpp.xcframework"; mkdir -p "$frameworks"
xcodebuild -create-xcframework -framework "$framework" -output "$frameworks/audiocpp.xcframework"
echo "$version" > "$frameworks/audiocpp.version"
