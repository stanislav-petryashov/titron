#!/bin/bash
# Usage: check_quit.sh [Titron.app]. Titron must quit without a crash when it is asked to while the models are still loading, and later.
set -euo pipefail
app="${1:-$(cd "$(dirname "$0")/.." && pwd)/Packages/Titron/.build/Titron.app}"
if pgrep -qx Titron; then echo "Close Titron first"; exit 2; fi
swiftc -o "${TMPDIR:-/tmp}/titron-quit" - <<< 'import AppKit
let pid = pid_t(CommandLine.arguments[1])!
while NSRunningApplication(processIdentifier: pid)?.isFinishedLaunching != true { usleep(20_000) }
usleep(UInt32(Double(CommandLine.arguments[2])! * 1e6))
NSRunningApplication(processIdentifier: pid)?.terminate()'
for after in 0 0.3 0.7 1.1 1.6 2.5 7; do
    # A child of this script, so that a crash shows in the exit code.
    "$app/Contents/MacOS/Titron" >/dev/null 2>&1 & pid=$!
    "${TMPDIR:-/tmp}/titron-quit" "$pid" "$after"
    ( sleep 15; kill -9 "$pid" 2>/dev/null ) & guard=$!; disown
    code=0; wait "$pid" 2>/dev/null || code=$?; kill "$guard" 2>/dev/null || true
    [ "$code" = 0 ] && echo "ok     quit after $after s" || { echo "FAILED quit after $after s: exit code $code (134 crash, 137 hangs)"; failed=1; }
done
exit "${failed:-0}"
