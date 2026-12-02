#!/bin/bash
set -euo pipefail

if [[ $# -gt 1 ]]; then
    printf 'Usage: %s [output-directory]\n' "$0" >&2
    exit 2
fi

if [[ $(uname -s) != Darwin ]]; then
    printf 'Workmate installer packages must be created on macOS.\n' >&2
    exit 1
fi

root="$(cd -- "$(dirname -- "$0")/.." && pwd -P)"
output="${1:-$root/build}"
mkdir -p -- "$output"
output="$(cd -- "$output" && pwd -P)"
architecture="${WORKMATE_ARCH:-$(uname -m)}"
case "$architecture" in
    arm64|x86_64) ;;
    *)
        printf 'Unsupported package architecture: %s\n' "$architecture" >&2
        exit 1
        ;;
esac

"$root/scripts/build.sh" "$output" >/dev/null
app="$output/Workmate.app"
expected_version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")"
base_name="Workmate-v$expected_version-macOS-$architecture"
dmg="$output/$base_name.dmg"
zip="$output/$base_name.zip"
dmg_temp="$output/.${base_name}-$$.dmg"
zip_temp="$output/.${base_name}-$$.zip"
image_root="$(mktemp -d "${TMPDIR:-/tmp}/workmate-image.XXXXXX")"
mount_point="$(mktemp -d "${TMPDIR:-/tmp}/workmate-mount.XXXXXX")"
mounted=0

cleanup() {
    if [[ "$mounted" == 1 ]]; then
        /usr/bin/hdiutil detach -quiet "$mount_point" || true
    fi
    rm -rf -- "$image_root" "$mount_point"
    rm -f -- "$dmg_temp" "$zip_temp"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

/usr/bin/ditto "$app" "$image_root/Workmate.app"
ln -s /Applications "$image_root/Applications"
/usr/bin/hdiutil create -quiet -volname "Workmate $expected_version" -srcfolder "$image_root" -ov -format UDZO "$dmg_temp"
/usr/bin/ditto -c -k --sequesterRsrc --keepParent "$app" "$zip_temp"

/usr/bin/hdiutil attach -quiet -nobrowse -readonly -mountpoint "$mount_point" "$dmg_temp"
mounted=1
if [[ ! -d "$mount_point/Workmate.app" || ! -L "$mount_point/Applications" ]]; then
    printf 'Installer image is missing Workmate.app or its Applications shortcut.\n' >&2
    exit 1
fi
/usr/bin/codesign --verify --strict "$mount_point/Workmate.app"
/usr/bin/plutil -lint "$mount_point/Workmate.app/Contents/Info.plist" >/dev/null
version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$mount_point/Workmate.app/Contents/Info.plist")"
if [[ "$version" != "$expected_version" ]]; then
    printf 'Unexpected installer version: %s\n' "$version" >&2
    exit 1
fi
"$root/scripts/verify-gallery.sh" "$mount_point/Workmate.app" "${WORKMATE_GALLERY_PACK:+600}"
/usr/bin/hdiutil detach -quiet "$mount_point"
mounted=0
mv -f -- "$dmg_temp" "$dmg"
mv -f -- "$zip_temp" "$zip"
printf '%s\n%s\n' "$dmg" "$zip"
