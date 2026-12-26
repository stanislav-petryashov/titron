#!/bin/bash
# Usage: app.sh <Titron | titron-bench>. Builds the product as a signed app: Packages/Titron/.build/<product>.app
set -euo pipefail
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
product="$1" version=0.4.0
root="$(cd "$(dirname "$0")/.." && pwd)"; package="$root/Packages/Titron"; built="$package/.build/out/Products/Release"; app="$package/.build/$product.app"
"$root/scripts/audiocpp.sh" >&2
swift build -c release --product "$product" --build-system swiftbuild --package-path "$package" >&2
# The permission belongs to the signature, so all builds are signed with one certificate.
"$root/scripts/signing.sh"; keychain="$root/.signing/dev.keychain-db"; security unlock-keychain -p "$(cat "$root/.signing/password")" "$keychain"
identity="$(security find-certificate -Z "$keychain" | awk '/SHA-1/{print $3}')"
made="$(cat "$built/$product" "$package"/Localization/*/*.strings "$package/Resources/Titron.icns" "$package/Resources/ThirdPartyLicenses.txt" "$package/Frameworks/audiocpp.version" "$0" | shasum)"
if [ "$made" != "$(cat "$package/.build/$product.made" 2>/dev/null)" ]; then
    rm -rf "$app"; mkdir -p "$app/Contents/MacOS" "$app/Contents/Frameworks" "$app/Contents/Resources"
    cp "$built/$product" "$app/Contents/MacOS/"
    if [ "$product" = Titron ]; then
        cp -R "$built/llama.framework" "$built/audiocpp.framework" "$built/Sparkle.framework" "$app/Contents/Frameworks/"; cp -R "$package"/Localization/*.lproj "$package/Resources/Titron.icns" "$package/Resources/ThirdPartyLicenses.txt" "$app/Contents/Resources/"; cp "$root/LICENSE" "$app/Contents/Resources/LICENSE.txt"
        llama="$app/Contents/Frameworks/llama.framework/Versions/Current/llama"; lipo -thin arm64 "$llama" -output "$llama"  # audio.cpp is only for Apple silicon.
        rm -r "$app"/Contents/Frameworks/Sparkle.framework/{,Versions/B/}XPCServices  # Only for apps in the sandbox.
        install_name_tool -add_rpath @executable_path/../Frameworks "$app/Contents/MacOS/$product"
    fi
    cat > "$app/Contents/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>dev.titron.$(echo "$product" | sed 's/^titron-//' | tr '[:upper:]' '[:lower:]')</string>
<key>CFBundleShortVersionString</key><string>$version</string>
<key>CFBundleVersion</key><string>$version</string>
<key>CFBundleName</key><string>$product</string>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundleLocalizations</key><array><string>en</string><string>ru</string><string>es</string><string>pt-BR</string></array>
<key>CFBundleIconFile</key><string>Titron</string>
<key>CFBundleExecutable</key><string>$product</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSMinimumSystemVersion</key><string>26.0</string>
<key>NSHighResolutionCapable</key><true/>
<key>LSUIElement</key><true/>
<key>SUFeedURL</key><string>https://github.com/stanislav-petryashov/titron/releases/latest/download/appcast.xml</string>
<key>SUPublicEDKey</key><string>0CU/AjIzY92ULVTN1nnRyGd1Umd4tPAB/oRlqFsmMmA=</string>
<key>SUEnableAutomaticChecks</key><true/>
<key>SUAllowsAutomaticUpdates</key><false/>
<key>NSAudioCaptureUsageDescription</key><string>Titron needs the sound of your Mac for the subtitles. It stays in memory and is not recorded.</string>
<key>NSMicrophoneUsageDescription</key><string>Titron needs the microphone to save your words in calls. Only text goes to the disk.</string>
</dict></plist>
P
    # The hardened runtime keeps the code of other programs out of Titron, which hears the Mac and the microphone.
    # Without a Developer ID our certificate has no team, so macOS would refuse our own frameworks too: hence the second entitlement.
    cat > "$package/.build/entitlements.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>com.apple.security.device.audio-input</key><true/>
<key>com.apple.security.cs.disable-library-validation</key><true/>
</dict></plist>
P
    sign() { codesign --force --options runtime --keychain "$keychain" --sign "$identity" "$@"; }
    sign --deep "$app"; sign --entitlements "$package/.build/entitlements.plist" "$app"; echo "$made" > "$package/.build/$product.made"
fi
