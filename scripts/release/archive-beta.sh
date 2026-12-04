#!/bin/bash
# Archives GymSpotSoloBeta (Beta, TestFlight) and exports an App Store Connect .ipa (specs/02 "Dağıtım").
# The build number is a UTC timestamp, so every upload is newer than the last.
#   scripts/release/archive-beta.sh [--upload] [out-dir]
# --upload sends the build to App Store Connect with the Apple account signed in to Xcode; nothing is stored here.
set -euo pipefail
cd "$(dirname "$0")/../.."

upload=false
if [[ "${1:-}" == "--upload" ]]; then upload=true; shift; fi
out="${1:-build/testflight}"
build=$(date -u +%Y%m%d%H%M)
archive="$out/GymSpotSoloBeta-$build.xcarchive"
mkdir -p "$out"

xcodebuild archive -project GymSpotSolo.xcodeproj -scheme GymSpotSoloBeta -configuration Beta \
  -destination 'generic/platform=iOS' -archivePath "$archive" -allowProvisioningUpdates \
  CURRENT_PROJECT_VERSION="$build"

destination=export
$upload && destination=upload
opts="$out/ExportOptions.plist"
cat > "$opts" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key><string>app-store-connect</string>
  <key>destination</key><string>$destination</string>
  <key>signingStyle</key><string>automatic</string>
  <key>manageAppVersionAndBuildNumber</key><false/>
</dict>
</plist>
PLIST

xcodebuild -exportArchive -archivePath "$archive" -exportPath "$out/export-$build" -exportOptionsPlist "$opts" -allowProvisioningUpdates

# AC-2.7: the archived app carries the icon and the export-compliance answer
plist="$archive/Products/Applications/GymSpotSoloBeta.app/Info.plist"
[[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$plist")" == "$build" ]] || { echo "build number not applied" >&2; exit 1; }
[[ "$(/usr/libexec/PlistBuddy -c 'Print :ITSAppUsesNonExemptEncryption' "$plist")" == "false" ]] || { echo "encryption key missing" >&2; exit 1; }
/usr/libexec/PlistBuddy -c 'Print :CFBundleIcons:CFBundlePrimaryIcon:CFBundleIconName' "$plist" >/dev/null || { echo "app icon missing" >&2; exit 1; }
echo "build $build: $archive"
$upload && echo "uploaded to App Store Connect" || echo "ipa: $out/export-$build"
