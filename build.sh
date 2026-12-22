#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
sparkle=$(./sparkle.sh)
app="rack.app/Contents"
mkdir -p "$app/MacOS" "$app/Resources" .build/rack.iconset
plutil -lint Info.plist
cp Info.plist "$app/"
mkdir -p "$app/Frameworks"
ditto "$sparkle/Sparkle.framework" "$app/Frameworks/Sparkle.framework"
cp "$sparkle/LICENSE" "$app/Resources/Sparkle-LICENSE.txt"
if [[ ! -f "$app/Resources/rack.icns" || Icon.swift -nt "$app/Resources/rack.icns" ]]; then
    swift -module-cache-path .build/cache Icon.swift
    iconutil -c icns .build/rack.iconset -o "$app/Resources/rack.icns"
fi
archs=("$(uname -m)")
if [[ "${1:-}" == --universal ]]; then
    archs=(arm64 x86_64)
fi
binaries=()
for arch in "${archs[@]}"; do
    binary=".build/rack-$arch"
    swiftc -parse-as-library -target "$arch-apple-macosx14.0" -module-cache-path .build/cache \
        -F "$sparkle" -Xlinker -rpath -Xlinker @executable_path/../Frameworks \
        -Osize -whole-module-optimization Sources/*.swift -o "$binary"
    binaries+=("$binary")
done
if [[ ${#binaries[@]} == 1 ]]; then
    mv "${binaries[0]}" .build/rack
else
    lipo -create "${binaries[@]}" -output .build/rack
fi
mv .build/rack "$app/MacOS/rack"
codesign --force --sign - rack.app
codesign --verify --deep --strict --verbose=2 rack.app
du -sh rack.app
