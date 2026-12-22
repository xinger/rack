#!/bin/bash
# Use Sparkle's universal, pre-built framework and release tools.
set -euo pipefail
cd "$(dirname "$0")"
version=2.11.0
sha=34940e60a4f8a0b1c3bcbb8a6ecc15a0708b55d0b667e9a3bfc732df354bb89e
cache="${RACK_BUILD_ROOT:-$PWD/.build}/sparkle-$version"
if [[ ! -x "$cache/bin/generate_appcast" || ! -f "$cache/Sparkle.framework/Sparkle" ]]; then
    mkdir -p "$(dirname "$cache")"
    stage=$(mktemp -d "$cache.XXXXXXXX")
    trap 'rm -rf -- "$stage"' EXIT
    url="https://github.com/sparkle-project/Sparkle/releases/download/$version/Sparkle-$version.tar.xz"
    curl -fsSL --retry 3 -o "$stage/archive.tar.xz" "$url"
    echo "$sha  $stage/archive.tar.xz" | shasum -a 256 -c - >&2
    mkdir "$stage/sdk"
    tar -xJf "$stage/archive.tar.xz" -C "$stage/sdk" ./Sparkle.framework ./bin ./LICENSE
    mkdir -p "$cache"
    ditto "$stage/sdk" "$cache"
fi
echo "$cache"
