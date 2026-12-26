#!/bin/bash
# Fails when a text of the interface has no translation into one of the languages, a translation is not used any more or has other placeholders than its key.
set -euo pipefail
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
package="$(cd "$(dirname "$0")/.." && pwd)/Packages/Titron"; work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
xcrun xcstringstool extract --modern-localizable-strings --SwiftUI --all-potential-swift-keys -o "$work" "$package"/Sources/Titron/*.swift
for language in "$package"/Localization/*.lproj; do
    mkdir "$work/$(basename "$language")"
    for table in Localizable InfoPlist; do plutil -convert json -o "$work/$(basename "$language")/$table.json" "$language/$table.strings"; done
done
python3 - "$work" <<'P'
import glob, json, os, re, sys
def plain(key): return re.sub(r"%(\d\$)?(arg|@|lld)", "%@", key)  # The tool does not know the types.
def placeholders(text):
    """Which argument is of which type, and how many signs of percent. Without a number the arguments go in order."""
    marks = re.findall(r"%(?:(\d)\$)?(@|lld|%)", text); order = iter(range(1, 10))
    return {(int(number or next(order)), kind) for number, kind in marks if kind != "%"}, sum(kind == "%" for _, kind in marks)
found = {"Localizable": set(), "__PotentialKeys": set()}
for path in glob.glob(sys.argv[1] + "/*.stringsdata"):
    for table, texts in json.load(open(path))["tables"].items(): found[table] |= {plain(text["key"]) for text in texts}
# A text chosen by a condition is only a potential key. Lone words among them are not checked: they look like any other string in the code.
maybe = {key for key in found["__PotentialKeys"] if re.match(r"[A-Z][a-z]+[ …]", key)}
failed = False
for folder in sorted(glob.glob(sys.argv[1] + "/*.lproj")):
    name = os.path.basename(folder).removesuffix(".lproj")
    texts, questions = (json.load(open(f"{folder}/{table}.json")) for table in ("Localizable", "InfoPlist"))
    translated = {plain(key) for key in texts}
    problems = [f"no translation: {key}" for key in sorted((found["Localizable"] | maybe) - translated - {"Titron", "%@", ""})]
    problems += [f"not used: {key}" for key in sorted(translated - found["Localizable"] - found["__PotentialKeys"])]
    problems += [f"other placeholders: {key}" for key, text in texts.items() if placeholders(key) != placeholders(text)]
    problems += [f"no translation: {key}" for key in ("NSAudioCaptureUsageDescription", "NSMicrophoneUsageDescription") if not questions.get(key)]
    for problem in problems: print(f"{name}: {problem}")
    failed = failed or bool(problems)
sys.exit(failed)
P
echo "All texts are translated"
