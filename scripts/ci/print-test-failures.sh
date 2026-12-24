#!/usr/bin/env bash
# Prints each failed test with its messages from a result bundle (`xcodebuild -quiet` leaves Swift Testing's out).
#   scripts/ci/print-test-failures.sh <path.xcresult>
set -euo pipefail
[[ -d "$1" ]] || { echo "no result bundle: $1"; exit 0; }
xcrun xcresulttool get test-results tests --path "$1" | python3 -I -c '
import json, sys
def walk(node, name):
    kind = node.get("nodeType", "")
    if kind == "Test Case":
        name = node.get("name", "")
    if kind == "Failure Message":
        print(name, "::", node.get("name", ""))
    for child in node.get("children", []):
        walk(child, name)
for root in json.load(sys.stdin).get("testNodes", []):
    walk(root, "")
'
