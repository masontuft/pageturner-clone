#!/bin/bash
# Take simulator screenshots of the main screens, on iPhone and iPad, in light
# and dark mode and at the largest text size.
#
# Usage: scripts/screenshots.sh <path to PageTurnClone.app> <output folder>

set -euo pipefail

appPath="$1"
outputDirectory="$2"
bundleIdentifier="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$appPath/Info.plist")"
mkdir -p "$outputDirectory"

# Three pages of blank staves, so no real sheet music is needed.
samplePath="$(mktemp -d)/sample.pdf"
xcrun --sdk macosx swift - "$samplePath" <<'SWIFT'
import AppKit
var page: CGRect = CGRect(x: 0, y: 0, width: 612, height: 792)
let context: CGContext = CGContext(URL(fileURLWithPath: CommandLine.arguments[1]) as CFURL, mediaBox: &page, nil)!
for _ in 0..<3 {
    context.beginPDFPage(nil)
    for staff in 0..<8 {
        for line in 0..<5 {
            context.stroke(CGRect(x: 40, y: 80 + staff * 85 + line * 8, width: 532, height: 0))
        }
    }
    context.endPDFPage()
}
context.closePDF()
SWIFT

capture() {
    local device="$1" name="$2"
    shift 2
    xcrun simctl terminate "$device" "$bundleIdentifier" 2>/dev/null || true
    xcrun simctl launch "$device" "$bundleIdentifier" "$@" > /dev/null
    sleep 6
    xcrun simctl io "$device" screenshot "$outputDirectory/$name.png" 2>/dev/null
}

for device in "iPhone 17 Pro" "iPad (A16)"; do
    prefix="$(echo "$device" | cut -d' ' -f1)"
    xcrun simctl bootstatus "$device" -b > /dev/null
    xcrun simctl install "$device" "$appPath"
    for style in light dark largest-text; do
        xcrun simctl ui "$device" appearance "$([ "$style" = dark ] && echo dark || echo light)"
        xcrun simctl ui "$device" content_size \
            "$([ "$style" = largest-text ] && echo accessibility-extra-extra-extra-large || echo large)"
        readerFolder="$(xcrun simctl get_app_container "$device" "$bundleIdentifier" data)/Library/Application Support/Reader"
        rm -rf "$readerFolder"
        capture "$device" "$prefix-setup-$style"
        # Arguments like these override UserDefaults for one launch.
        capture "$device" "$prefix-empty-$style" -hasCompletedSetup YES
        mkdir -p "$readerFolder"
        cp "$samplePath" "$readerFolder/current.pdf"
        capture "$device" "$prefix-reader-$style" -hasCompletedSetup YES -lastDocumentName "Sample Score"
    done
    xcrun simctl shutdown "$device"
done
ls "$outputDirectory"
