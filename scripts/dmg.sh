#!/bin/sh
# Packs Pastry.app into a disk image with an Applications shortcut, so people can drag it across.
# Uses only tools that ship with macOS. The image is a download convenience: Sparkle updates and the
# Homebrew cask still use the zip.
#
#   scripts/dmg.sh build/Pastry.app build/release/Pastry-0.2.0.dmg
set -eu

APP="${1:?usage: scripts/dmg.sh <Pastry.app> <output.dmg>}"
OUT="${2:?usage: scripts/dmg.sh <Pastry.app> <output.dmg>}"
[ -d "$APP" ] || { echo "No app at $APP." >&2; exit 1; }

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

ditto "$APP" "$STAGE/Pastry.app"
ln -s /Applications "$STAGE/Applications"

mkdir -p "$(dirname "$OUT")"
rm -f "$OUT"
hdiutil create -quiet -volname "Pastry" -srcfolder "$STAGE" -fs HFS+ -format UDZO "$OUT"
hdiutil verify -quiet "$OUT"
echo "$OUT"
