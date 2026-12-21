#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

# Use a device ID if supplied; otherwise prefer a booted iPhone 17 Pro.
device="${IOS_SIMULATOR_UDID:-}"
if [[ -z "$device" ]]; then
  device=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
devices = [d for runtime, ds in json.load(sys.stdin)["devices"].items()
           if ".iOS-" in runtime for d in ds if d["name"] == "iPhone 17 Pro"]
if not devices:
    sys.exit("No iPhone 17 Pro simulator. Set IOS_SIMULATOR_UDID to an available iPhone.")
print(next((d for d in devices if d["state"] == "Booted"), devices[-1])["udid"])
')
fi
xcrun simctl bootstatus "$device" -b
developer_dir=$(xcode-select -p)
if [[ -d "$developer_dir/../Applications/DeviceHub.app" ]]; then
  open -a "$developer_dir/../Applications/DeviceHub.app"
else
  open -a "$developer_dir/Applications/Simulator.app" --args -CurrentDeviceUDID "$device"
fi

derived="build/shunji-ios-simulator"
xcodebuild -quiet -workspace ios/Runner.xcworkspace -scheme Runner -configuration Debug \
  -destination "platform=iOS Simulator,id=$device" -derivedDataPath "$derived" build
app="$derived/Build/Products/Debug-iphonesimulator/Runner.app"
bundle=$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$app/Info.plist")
xcrun simctl install "$device" "$app"
xcrun simctl launch "$device" "$bundle"
