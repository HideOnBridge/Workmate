#!/bin/bash
set -euo pipefail

if [[ $# -lt 1 || $# -gt 2 ]]; then
    printf 'Usage: %s path/to/Workmate.app [expected-count]\n' "$0" >&2
    exit 2
fi

root="$(cd -- "$(dirname -- "$0")/.." && pwd -P)"
app="$(cd -- "$1" && pwd -P)"
test_dir="$(mktemp -d "${TMPDIR:-/tmp}/workmate-gallery-test.XXXXXX")"
trap 'rm -rf -- "$test_dir"' EXIT
probe="$test_dir/GalleryTest.app/Contents"
mkdir -p "$probe/MacOS"
ln -s "$app/Contents/Resources" "$probe/Resources"
/usr/bin/ditto "$app/Contents/Info.plist" "$probe/Info.plist"
/usr/libexec/PlistBuddy -c 'Set :CFBundleIdentifier com.example.workmate.gallery-test' "$probe/Info.plist"
/usr/bin/xcrun swiftc -warnings-as-errors -parse-as-library "$root/RestGallery.swift" "$root/tests/PackagedGalleryTests.swift" \
    -framework AppKit -framework ImageIO -o "$probe/MacOS/Workmate"
"$probe/MacOS/Workmate" "${2:-17}"
