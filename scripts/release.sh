#!/bin/bash
# Archive Face Page Turner from main and upload it to TestFlight.
#
# Usage: scripts/release.sh [--check] [--skip-tests]
#   --check        Run the safety checks only. Archives and uploads nothing.
#   --skip-tests   Skip the unit tests. Use only when they just passed.
#
# Signing and upload use an App Store Connect API key, not the Apple account
# saved in Xcode, whose keychain entry keeps breaking. Settings come from
# .release.env (see .release.env.example), which git ignores.
#
# The build is uploaded without the internal-testing-only restriction, so it can
# go to external TestFlight groups. That choice is fixed at upload: a build
# uploaded as internal only can never be changed.
#
# The script stops on the first failure and never retries. It does not change
# Info.plist: bump the build number in a pull request, merge it, then release.

set -euo pipefail

repoRoot="$(cd "$(dirname "$0")/.." && pwd)"
cd "$repoRoot"

isCheckOnly=false
shouldSkipTests=false
for argument in "$@"; do
    case "$argument" in
        --check) isCheckOnly=true ;;
        --skip-tests) shouldSkipTests=true ;;
        *) echo "Unknown option: $argument" >&2; exit 2 ;;
    esac
done

fail() {
    echo "Release stopped: $1" >&2
    exit 1
}

if [ -f "$repoRoot/.release.env" ]; then
    # shellcheck disable=SC1091
    source "$repoRoot/.release.env"
fi

simulatorName="${SIMULATOR_NAME:-iPhone 17 Pro}"
plistPath="$repoRoot/PageTurnClone/Info.plist"

# 1. Checks that need no network or build.
for name in ASC_KEY_PATH ASC_KEY_ID ASC_ISSUER_ID ASC_TEAM_ID; do
    [ -n "${!name:-}" ] || fail "$name is not set. Copy .release.env.example to .release.env and fill it in."
done
[ -f "$ASC_KEY_PATH" ] || fail "No key file at $ASC_KEY_PATH."

[ "$(git branch --show-current)" = "main" ] || fail "Release from main. You are on $(git branch --show-current)."
if ! git diff --quiet || ! git diff --cached --quiet; then
    fail "Tracked files have uncommitted changes. Commit or discard them first."
fi
git fetch --quiet origin main
[ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)" ] || fail "main is not level with origin/main. Pull first."

version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$plistPath")"
buildNumber="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$plistPath")"
archiveDirectory="$HOME/Library/Developer/Xcode/Archives/$(date +%Y-%m-%d)"
archivePath="$archiveDirectory/FacePageTurner-$buildNumber-$(git rev-parse --short HEAD).xcarchive"
[ ! -e "$archivePath" ] || fail "$archivePath already exists. Remove it, or bump the build number."

# App Store Connect rejects an upload whose bundle ID has no app record.
bundleIdentifier="$(xcodebuild -showBuildSettings -project PageTurnClone.xcodeproj -target PageTurnClone \
    -configuration Release 2>/dev/null | awk '$1 == "PRODUCT_BUNDLE_IDENTIFIER" { print $3; exit }')"
[ -n "$bundleIdentifier" ] || fail "Could not read the bundle ID from the project."

echo "Checks passed. Releasing $version ($buildNumber) from $(git rev-parse --short HEAD)."
echo "Bundle ID: $bundleIdentifier. It must match App Information in App Store Connect."
echo "Audience: internal and external TestFlight testers."
if [ "$isCheckOnly" = true ]; then
    echo "Check only: nothing archived or uploaded."
    exit 0
fi

# 2. Tests.
if [ "$shouldSkipTests" = false ]; then
    echo "Running tests on $simulatorName..."
    xcodebuild test -quiet -project PageTurnClone.xcodeproj -scheme PageTurnClone \
        -destination "platform=iOS Simulator,name=$simulatorName"
fi

# 3. Archive unsigned. Signing happens at export, as for builds 1 to 5.
echo "Archiving..."
mkdir -p "$archiveDirectory"
xcodebuild archive -quiet -project PageTurnClone.xcodeproj -scheme PageTurnClone \
    -configuration Release -destination 'generic/platform=iOS' \
    -archivePath "$archivePath" CODE_SIGNING_ALLOWED=NO

# 4. Sign and upload with the API key.
workDirectory="$(mktemp -d)"
cat > "$workDirectory/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>destination</key>
    <string>upload</string>
    <key>method</key>
    <string>app-store-connect</string>
    <key>signingStyle</key>
    <string>automatic</string>
    <key>teamID</key>
    <string>$ASC_TEAM_ID</string>
    <key>testFlightInternalTestingOnly</key>
    <false/>
    <key>uploadSymbols</key>
    <true/>
    <key>stripSwiftSymbols</key>
    <true/>
</dict>
</plist>
PLIST

echo "Signing and uploading..."
xcodebuild -exportArchive -archivePath "$archivePath" \
    -exportOptionsPlist "$workDirectory/ExportOptions.plist" \
    -exportPath "$workDirectory/export" \
    -allowProvisioningUpdates \
    -authenticationKeyPath "$ASC_KEY_PATH" \
    -authenticationKeyID "$ASC_KEY_ID" \
    -authenticationKeyIssuerID "$ASC_ISSUER_ID"

rm -rf "$workDirectory"
echo "Uploaded $version ($buildNumber). Archive: $archivePath"
echo "It shows in TestFlight after Apple finishes processing."
