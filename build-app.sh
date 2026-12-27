#!/bin/sh
set -eu
cd "$(dirname "$0")"
output="build/Piano Transfer.app"
mkdir -p "$output/Contents/MacOS" "$output/Contents/Resources" build/AppIcon.iconset
cp App/Info.plist "$output/Contents/"
xcrun swift Tools/Icon.swift build/AppIcon.iconset
iconutil -c icns build/AppIcon.iconset -o "$output/Contents/Resources/AppIcon.icns"
xcrun swiftc -O -parse-as-library -target "$(uname -m)-apple-macos14.0" Piano.swift Transfer.swift Performance.swift CoreMIDI.swift App/*.swift -o "$output/Contents/MacOS/PianoTransfer"
codesign --force --sign - "$output"
codesign --verify --strict "$output"
printf '%s\n' "$PWD/$output"
