#!/bin/sh
# Prepares a release by hand: tags the commit, builds Pastry.app, zips it, makes a disk image, and updates
# the cask in the Homebrew tap checkout. Pushes nothing. The release workflow (.github/workflows/release.yml) does the same
# on every `v*` tag, so you only need this to try a release locally.
#
#   scripts/release.sh 0.1.0
#
# TAP_DIR is the checkout of skalidindi/homebrew-tap (default ../homebrew-tap).
set -eu

cd "$(dirname "$0")/.."
VERSION="${1:?usage: scripts/release.sh <version, like 0.1.0>}"
TAG="v$VERSION"
TAP_DIR="${TAP_DIR:-../homebrew-tap}"

[ -z "$(git status --porcelain)" ] || { echo "Commit or stash your changes first." >&2; exit 1; }
[ "$(git rev-parse --abbrev-ref HEAD)" = "main" ] || { echo "Release from main." >&2; exit 1; }
git rev-parse "$TAG" >/dev/null 2>&1 && { echo "Tag $TAG already exists." >&2; exit 1; }

git tag -a "$TAG" -m "Pastry $VERSION"
scripts/bundle.sh >/dev/null
ZIP="build/release/Pastry-$VERSION.zip"
mkdir -p build/release
rm -f "$ZIP"
ditto -c -k --keepParent build/Pastry.app "$ZIP"
SHA="$(shasum -a 256 "$ZIP" | cut -d' ' -f1)"
DMG="build/release/Pastry-$VERSION.dmg"
scripts/dmg.sh build/Pastry.app "$DMG" >/dev/null
scripts/appcast.sh "$ZIP" "$VERSION" >/dev/null
echo "Wrote build/release/appcast.xml (upload it with the zip)"

if [ -f "$TAP_DIR/Casks/pastry.rb" ]; then
    sed -i '' -e "s/^  version \".*\"/  version \"$VERSION\"/" -e "s/^  sha256 \".*\"/  sha256 \"$SHA\"/" \
        "$TAP_DIR/Casks/pastry.rb"
    echo "Updated $TAP_DIR/Casks/pastry.rb"
else
    echo "No tap checkout at $TAP_DIR; set TAP_DIR to update the cask." >&2
fi

cat <<MSG

Built $ZIP and $DMG
sha256 $SHA

Nothing is pushed. To publish:
  git push origin $TAG                      # the release workflow builds and uploads its own zip
or upload $ZIP and $DMG by hand at https://github.com/skalidindi/pastry/releases/new, then
  cd $TAP_DIR && git commit -am "pastry $VERSION" && git push
(A hand-uploaded zip must be this exact file, or the sha256 in the cask won't match.)
MSG
