#!/bin/bash
set -euo pipefail

if [[ $(uname -s) != Darwin ]]; then
    printf 'Workmate tests require macOS.\n' >&2
    exit 1
fi

root="$(cd -- "$(dirname -- "$0")/.." && pwd -P)"
test_dir="$(mktemp -d "${TMPDIR:-/tmp}/workmate-tests.XXXXXX")"
trap 'rm -rf -- "$test_dir"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

/usr/bin/xcrun swiftc -warnings-as-errors "$root/ReminderSchedule.swift" "$root/tests/ReminderScheduleTests.swift" \
    -o "$test_dir/ReminderScheduleTests"
/usr/bin/xcrun swiftc -warnings-as-errors "$root/ReminderSchedule.swift" "$root/ActivityHistory.swift" "$root/tests/ActivityHistoryTests.swift" \
    -o "$test_dir/ActivityHistoryTests"
/usr/bin/xcrun swiftc -warnings-as-errors "$root/FocusSession.swift" "$root/tests/FocusSessionTests.swift" \
    -o "$test_dir/FocusSessionTests"
"$test_dir/ReminderScheduleTests"
"$test_dir/ActivityHistoryTests"
"$test_dir/FocusSessionTests"
/usr/bin/xcrun swiftc -warnings-as-errors "$root/FallingBlocksGame.swift" "$root/tests/FallingBlocksTests.swift" \
    -o "$test_dir/FallingBlocksTests"
/usr/bin/xcrun swiftc -warnings-as-errors "$root/MeadowAdventure.swift" "$root/tests/MeadowAdventureTests.swift" \
    -o "$test_dir/MeadowAdventureTests"
"$test_dir/FallingBlocksTests"
"$test_dir/MeadowAdventureTests"
/usr/bin/xcrun swiftc -warnings-as-errors "$root/MiniGameSession.swift" "$root/tests/MiniGameSessionTests.swift" \
    -o "$test_dir/MiniGameSessionTests"
"$test_dir/MiniGameSessionTests"
/usr/bin/xcrun swiftc -warnings-as-errors -parse-as-library "$root/ArcadeSaveStore.swift" "$root/tests/ArcadeSaveStoreTests.swift" \
    -o "$test_dir/ArcadeSaveStoreTests"
"$test_dir/ArcadeSaveStoreTests"
/usr/bin/xcrun swiftc -warnings-as-errors -parse-as-library "$root/ReminderSchedule.swift" "$root/SmartPresence.swift" "$root/AmbientSoundEngine.swift" "$root/WorkspaceTools.swift" "$root/tests/V3FeaturesTests.swift" \
    -framework AppKit -framework CoreAudio -framework AVFoundation -o "$test_dir/V3FeaturesTests"
"$test_dir/V3FeaturesTests"
/usr/bin/xcrun swiftc -warnings-as-errors -parse-as-library "$root/ReminderSchedule.swift" "$root/ActivityHistory.swift" "$root/PersonaAndReport.swift" "$root/ClipboardHistory.swift" "$root/CalendarIntegration.swift" "$root/SnippetsStore.swift" "$root/CommandPalette.swift" "$root/tests/V4FeaturesTests.swift" \
    -framework AppKit -framework SwiftUI -framework EventKit -framework Carbon -o "$test_dir/V4FeaturesTests"
"$test_dir/V4FeaturesTests"
/usr/bin/xcrun swiftc -warnings-as-errors -parse-as-library "$root/ReminderSchedule.swift" "$root/ActivityHistory.swift" "$root/SmartPresence.swift" "$root/AmbientSoundEngine.swift" "$root/WorkspaceTools.swift" "$root/PersonaAndReport.swift" "$root/ClipboardHistory.swift" "$root/SnippetsStore.swift" "$root/FloatingPins.swift" "$root/SystemPulse.swift" "$root/WorldClockAndCountdown.swift" "$root/BookReader.swift" "$root/CommandPalette.swift" "$root/KeepAwakeAndWarmth.swift" "$root/AppTimeInsights.swift" "$root/BackupAndTransfer.swift" "$root/RestGallery.swift" "$root/tests/V5FeaturesTests.swift" \
    -framework AppKit -framework SwiftUI -framework CoreAudio -framework AVFoundation -framework Carbon -framework IOKit -framework WebKit -framework PDFKit -framework ImageIO -o "$test_dir/V5FeaturesTests"
"$test_dir/V5FeaturesTests"
/usr/bin/xcrun swiftc -warnings-as-errors -parse-as-library "$root/ReminderSchedule.swift" "$root/ActivityHistory.swift" "$root/SmartPresence.swift" "$root/AmbientSoundEngine.swift" "$root/WorkspaceTools.swift" "$root/PersonaAndReport.swift" "$root/ClipboardHistory.swift" "$root/SnippetsStore.swift" "$root/FloatingPins.swift" "$root/SystemPulse.swift" "$root/WorldClockAndCountdown.swift" "$root/BookReader.swift" "$root/CommandPalette.swift" "$root/KeepAwakeAndWarmth.swift" "$root/AppTimeInsights.swift" "$root/BackupAndTransfer.swift" "$root/tests/V6FeaturesTests.swift" \
    -framework AppKit -framework SwiftUI -framework CoreAudio -framework AVFoundation -framework Carbon -framework IOKit -framework WebKit -framework PDFKit -o "$test_dir/V6FeaturesTests"
"$test_dir/V6FeaturesTests"
node --test "$root"/tests/arcade/*.test.js
/usr/bin/xcrun swiftc -warnings-as-errors -parse-as-library "$root/ArcadeSaveStore.swift" "$root/tests/ArcadeWebKitTests.swift" \
    -framework AppKit -framework WebKit -o "$test_dir/ArcadeWebKitTests"
WORKMATE_QA_OUTPUT="$root/build/mature-qa" "$test_dir/ArcadeWebKitTests" "$root/Resources/Arcade/index.html"
