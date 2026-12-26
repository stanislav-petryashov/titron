#!/bin/bash
# Usage: run.sh <Titron | titron-bench> [arguments]. Builds the product as an app and runs it.
# macOS asks for audio permission only for a bundle with usage descriptions started by LaunchServices; without the permission a tap silently returns zeros.
set -euo pipefail
product="$1"; shift
root="$(cd "$(dirname "$0")/.." && pwd)"; app="$root/Packages/Titron/.build/$product.app"
"$root/scripts/app.sh" "$product"
log="$(mktemp -t "$product")"; trap 'rm -f "$log"' EXIT
open -n -W --stdout "$log" --stderr "$log" "$app" --args "$@" & opened=$!
tail -f "$log" & follower=$!
wait "$opened" || true; sleep 0.3; kill "$follower"; wait "$follower" 2>/dev/null || true
