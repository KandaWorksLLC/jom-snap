#!/bin/bash
# Type-checks the game's Swift on Linux, against empty stand-ins for Apple's frameworks (stubs/). It catches wrong
# names, types and arguments in our own code in seconds, without a Mac or GitHub. It is not a build: it can't tell
# whether an Apple call really exists, and it leaves out CameraManager (all but reading clothes), OutlineMaker's
# simulator branch, SoundFX, Music, Diagnostics and AppDelegate. Only Xcode has the last word.
# Usage: check.sh [folder with the compiler from get-swift.sh]
set -uo pipefail
cd "$(dirname "$0")"
export PATH=$PATH:${1:-/tmp/swift-linux}/usr/bin
APP=../../JomSnap
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
while read -r f; do
    sed -E 's/^(@[a-zA-Z_]+ )?import .*/import Foundation/; s/\] as CFArray/].cf/' "$f" > "$W/$(basename "$f")"
done < <(find $APP -name '*.swift' | grep -vE '/(SoundFX|Music|Diagnostics|AppDelegate|CameraManager|JomSnapApp)\.swift$')
# One expression is too slow for the compiler against the stand-ins; say its types.
sed -i 's/by: 0.05).max { a, b in/by: 0.05).max { (a: CGFloat, b: CGFloat) -> Bool in/' "$W/MoreModes.swift"
{ echo 'import Foundation'; echo 'final class CameraPart {'; sed -n '/private func readClothes/,/^    }$/p' $APP/Camera/CameraManager.swift; echo '}'; } > "$W/CameraPart.swift"
swiftc -typecheck -D DEBUG -swift-version 5 -suppress-warnings -module-name JomSnap "$W"/*.swift stubs/*.swift 2>&1 | sed "s#$W/##" | tee "$W/out" | grep -E '^[A-Za-z/]+\.swift:[0-9]+.*error:'
if grep -q 'error:' "$W/out"; then exit 1; fi
echo "Type check passed ($(ls "$W"/*.swift | wc -l) files)"
