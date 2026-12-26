#!/bin/bash
# Fails when a text of the interface has no Russian translation or a translation is not used any more.
set -euo pipefail
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
package="$(cd "$(dirname "$0")/.." && pwd)/Packages/Titron"; work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
xcrun xcstringstool extract --modern-localizable-strings --SwiftUI --all-potential-swift-keys -o "$work" "$package"/Sources/Titron/*.swift
plutil -convert json -o "$work/ru.json" "$package/Localization/ru.lproj/Localizable.strings"
python3 - "$work" <<'P'
import glob, json, re, sys
def plain(key): return re.sub(r"%(\d\$)?(arg|@|lld)", "%@", key)  # The tool does not know the types.
found = {"Localizable": set(), "__PotentialKeys": set()}
for path in glob.glob(sys.argv[1] + "/*.stringsdata"):
    for table, texts in json.load(open(path))["tables"].items(): found[table] |= {plain(text["key"]) for text in texts}
russian = {plain(key) for key in json.load(open(sys.argv[1] + "/ru.json"))}
# A text chosen by a condition is only a potential key. Lone words among them are not checked: they look like any other string in the code.
maybe = {key for key in found["__PotentialKeys"] if re.match(r"[A-Z][a-z]+[ …]", key)}
missing, unused = (found["Localizable"] | maybe) - russian - {"Titron", "%@", ""}, russian - found["Localizable"] - found["__PotentialKeys"]
for key in sorted(missing): print("no translation:", key)
for key in sorted(unused): print("not used:", key)
sys.exit(bool(missing or unused))
P
echo "All texts are translated"
