#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="rack.app/Contents"
mkdir -p "$app/MacOS" "$app/Resources" .build/rack.iconset
plutil -lint Info.plist
cp Info.plist "$app/"
if [[ ! -f "$app/Resources/rack.icns" || Icon.swift -nt "$app/Resources/rack.icns" ]]; then
    swift -module-cache-path .build/cache Icon.swift
    iconutil -c icns .build/rack.iconset -o "$app/Resources/rack.icns"
fi
swiftc -parse-as-library -target "$(uname -m)-apple-macosx14.0" -module-cache-path .build/cache -Osize -whole-module-optimization Sources/*.swift -o .build/rack
mv .build/rack "$app/MacOS/rack"
codesign --force --sign - rack.app
codesign --verify --strict --verbose=2 rack.app
du -sh rack.app
