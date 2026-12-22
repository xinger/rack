#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

case "${1:-}" in
    ""|--publish) ;;
    *) echo "Usage: ./release.sh [--publish]" >&2; exit 2 ;;
esac

if [[ -n "$(git status --porcelain)" ]]; then
    echo "Commit your changes before packaging a release." >&2
    exit 1
fi

commit=$(git rev-parse HEAD)
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
[[ "$version" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?$ ]] || exit 1
tag="v$version"
feed=$(plutil -extract SUFeedURL raw Info.plist)
build=$(plutil -extract CFBundleVersion raw Info.plist)
account=$(plutil -extract CFBundleIdentifier raw Info.plist)
export RACK_BUILD_ROOT="$PWD/.build"
sparkle=$(./sparkle.sh)
if [[ "$("$sparkle/bin/generate_keys" --account "$account" -p)" != "$(plutil -extract SUPublicEDKey raw Info.plist)" ]]; then
    echo "Missing or mismatched Sparkle signing key for $account." >&2
    exit 1
fi
if [[ "${1:-}" == --publish ]]; then
    repo=$(gh repo view --json nameWithOwner --jq .nameWithOwner)
    if [[ "$feed" != "https://github.com/$repo/releases/latest/download/appcast.xml" ]]; then
        echo "The Sparkle feed does not match $repo." >&2
        exit 1
    fi
    if [[ "$(gh api "repos/$repo/commits/main" --jq .sha)" != "$commit" ]]; then
        echo "Push this commit to $repo on main first." >&2
        exit 1
    fi
fi

out="$PWD/.build/releases/$tag"
mkdir -p "$out"
stage=$(mktemp -d "$PWD/.build/package.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT

# Keep local settings, old build products and untracked files out of the release.
git archive "$commit" | tar -x -C "$stage"
"$stage/build.sh" --universal
mkdir "$stage/disk"
mv "$stage/rack.app" "$stage/disk/"
app="$stage/disk/rack.app"
archs=$(lipo -archs "$app/Contents/MacOS/rack")
for arch in arm64 x86_64; do
    if [[ " $archs " != *" $arch "* ]]; then
        echo "Missing $arch in rack ($archs)" >&2
        exit 1
    fi
done
ln -s /Applications "$stage/disk/Applications"
hdiutil create -quiet -volname rack -srcfolder "$stage/disk" -format UDZO "$stage/rack.dmg"
hdiutil verify -quiet "$stage/rack.dmg"
ditto -c -k --sequesterRsrc --keepParent "$app" "$stage/rack.zip"
ditto -x -k "$stage/rack.zip" "$stage/check"
codesign --verify --deep --strict --all-architectures "$stage/check/rack.app"

# Verify startup in the extracted copy, leaving the signed deliverables untouched.
swiftc -parse-as-library -module-cache-path "$stage/.build/cache" -F "$sparkle" \
    -Xlinker -rpath -Xlinker @executable_path/../Frameworks "$stage/Tests/CheckUpdater.swift" -o "$stage/smoke"
testApp="$stage/check/rack.app"
mv "$stage/smoke" "$testApp/Contents/MacOS/rack"
codesign --force --sign - "$testApp"
"$testApp/Contents/MacOS/rack"

# The stable GitHub URL serves the latest feed. Each ZIP stays pinned to its tag.
url="${feed%/latest/download/appcast.xml}/download/$tag/"
mkdir "$stage/update"
mv "$stage/rack.zip" "$stage/update/"
cp "$stage/docs/release-notes/$version.md" "$stage/update/rack.md"
"$sparkle/bin/generate_appcast" --account "$account" --versions "$build" \
    --download-url-prefix "$url" --embed-release-notes "$stage/update"
xml="$stage/update/appcast.xml"
"$sparkle/bin/sign_update" --account "$account" --verify "$xml"
grep -Fq "url=\"${url}rack.zip\"" "$xml"
grep -Fq "<sparkle:version>$build</sparkle:version>" "$xml"
grep -Fq 'sparkle:edSignature=' "$xml"

mv "$stage/rack.dmg" "$stage/update/rack.zip" "$xml" "$out/"
(cd "$out" && shasum -a 256 rack.dmg rack.zip appcast.xml > SHA256SUMS)
echo "Built rack $version in $out"

if [[ "${1:-}" == --publish ]]; then
    gh release create "$tag" --repo "$repo" --target "$commit" --title "rack $version" \
        --notes-file "docs/release-notes/$version.md" \
        "$out/rack.dmg" "$out/rack.zip" "$out/appcast.xml" "$out/SHA256SUMS"
fi
