#!/bin/bash
set -euo pipefail

if [[ $# -gt 1 ]]; then
    printf 'Usage: %s [output-directory]\n' "$0" >&2
    exit 2
fi

if [[ $(uname -s) != Darwin ]]; then
    printf 'Workmate must be built on macOS.\n' >&2
    exit 1
fi

root="$(cd -- "$(dirname -- "$0")/.." && pwd -P)"
output="${1:-$root/build}"
if [[ ! -f "$root/Info.plist" ]]; then
    printf 'Missing app metadata: %s\n' "$root/Info.plist" >&2
    exit 1
fi

sources=(
    "$root/WorkmateApp.swift"
    "$root/ReminderSchedule.swift"
    "$root/ActivityHistory.swift"
    "$root/FocusSession.swift"
    "$root/ReminderPresentation.swift"
    "$root/WellnessViews.swift"
    "$root/HistoryViews.swift"
    "$root/OnboardingView.swift"
    "$root/FallingBlocksGame.swift"
    "$root/MeadowAdventure.swift"
    "$root/MiniGameSession.swift"
    "$root/MiniGameViews.swift"
    "$root/GameCanvasViews.swift"
    "$root/ArcadeLibrary.swift"
    "$root/ArcadeSaveStore.swift"
    "$root/ArcadeWebView.swift"
    "$root/SmartPresence.swift"
    "$root/AmbientSoundEngine.swift"
    "$root/WorkspaceTools.swift"
    "$root/EyeBreakOverlay.swift"
    "$root/V3Views.swift"
    "$root/PersonaAndReport.swift"
    "$root/ClipboardHistory.swift"
    "$root/CalendarIntegration.swift"
    "$root/CommandPalette.swift"
    "$root/V4Views.swift"
    "$root/KeepAwakeAndWarmth.swift"
    "$root/AppTimeInsights.swift"
    "$root/BackupAndTransfer.swift"
    "$root/FocusMiniPill.swift"
    "$root/V5Views.swift"
    "$root/RestGallery.swift"
    "$root/SnippetsStore.swift"
    "$root/FloatingPins.swift"
    "$root/SystemPulse.swift"
    "$root/WorldClockAndCountdown.swift"
    "$root/V6Views.swift"
    "$root/BookReader.swift"
    "$root/BookReaderViews.swift"
)
for source in "${sources[@]}"; do
    if [[ ! -f "$source" ]]; then
        printf 'Missing required Swift source: %s\n' "$source" >&2
        exit 1
    fi
done

mkdir -p -- "$output"
output="$(cd -- "$output" && pwd -P)"
app="$output/Workmate.app"
stage="$(mktemp -d "$output/.workmate-build.XXXXXX")"
previous="$stage/previous.app"
cleanup() {
    if [[ -d "$previous" && ! -e "$app" && ! -L "$app" ]]; then
        if ! mv -- "$previous" "$app"; then
            printf 'Previous bundle is still available at %s\n' "$previous" >&2
            return
        fi
    fi
    rm -rf -- "$stage"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

staged_app="$stage/Workmate.app"
contents="$staged_app/Contents"
mkdir -p -- "$contents/MacOS" "$contents/Resources"
cp -- "$root/Info.plist" "$contents/Info.plist"
cp -- "$root/LICENSE" "$contents/Resources/LICENSE.txt"
/usr/bin/plutil -lint "$contents/Info.plist" >/dev/null
if [[ -d "$root/Resources" ]]; then
    /usr/bin/ditto "$root/Resources" "$contents/Resources"
fi
if [[ -n "${WORKMATE_GALLERY_PACK:-}" ]]; then
    "$root/scripts/copy-gallery-pack.py" "$WORKMATE_GALLERY_PACK" "$contents/Resources/Gallery"
fi
icon_name="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIconFile' "$contents/Info.plist")"
if [[ ! -s "$contents/Resources/${icon_name%.icns}.icns" ]]; then
    printf 'Missing application icon; regenerate with: xcrun swift scripts/generate-icon.swift\n' >&2
    exit 1
fi
/usr/bin/sips -g format "$contents/Resources/${icon_name%.icns}.icns" >/dev/null

architecture="${WORKMATE_ARCH:-$(uname -m)}"
case "$architecture" in
    arm64|x86_64) ;;
    *)
        printf 'Unsupported build architecture: %s\n' "$architecture" >&2
        exit 1
        ;;
esac
/usr/bin/xcrun swiftc -O -warnings-as-errors -parse-as-library -target "${architecture}-apple-macosx15.0" \
    -o "$contents/MacOS/Workmate" "${sources[@]}" \
    -framework AppKit -framework SwiftUI -framework Charts -framework UserNotifications -framework ServiceManagement -framework WebKit -framework CoreAudio -framework AVFoundation -framework EventKit -framework Carbon -framework IOKit -framework PDFKit -framework ImageIO
/usr/bin/codesign --force --sign - "$staged_app"
/usr/bin/codesign --verify --strict "$staged_app"

if [[ -e "$app" || -L "$app" ]]; then
    plist_buddy=/usr/libexec/PlistBuddy
    bundle_id="$($plist_buddy -c 'Print :CFBundleIdentifier' "$root/Info.plist")"
    if [[ -L "$app" || ! -f "$app/Contents/Info.plist" ]] ||
        [[ "$($plist_buddy -c 'Print :CFBundleIdentifier' "$app/Contents/Info.plist" 2>/dev/null)" != "$bundle_id" ]]; then
        printf 'Refusing to replace an unrelated bundle at %s\n' "$app" >&2
        exit 1
    fi
    mv -- "$app" "$previous"
fi
mv -- "$staged_app" "$app"
printf '%s\n' "$app"
