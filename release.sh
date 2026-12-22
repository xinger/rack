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
if [[ "${1:-}" == --publish ]]; then
    repo=$(gh repo view --json nameWithOwner --jq .nameWithOwner)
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
codesign --verify --strict --all-architectures "$stage/check/rack.app"

mv "$stage/rack.dmg" "$stage/rack.zip" "$out/"
(cd "$out" && shasum -a 256 rack.dmg rack.zip > SHA256SUMS)
echo "Built rack $version in $out"

if [[ "${1:-}" == --publish ]]; then
    gh release create "$tag" --repo "$repo" --target "$commit" --title "rack $version" \
        --notes-file "docs/release-notes/$version.md" \
        "$out/rack.dmg" "$out/rack.zip" "$out/SHA256SUMS"
fi
