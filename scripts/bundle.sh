#!/bin/sh
# Builds build/Pastry.app from the SwiftPM executable.
#
#   scripts/bundle.sh            release build, ad-hoc signed
#   scripts/bundle.sh debug      debug build
#
# Signing: uses $PASTRY_SIGN_IDENTITY if set, else the first "Apple Development" certificate in the
# keychain (free with any Apple ID in Xcode), else ad-hoc. A real certificate keeps the app's identity
# stable, so macOS remembers its Accessibility permission across rebuilds. Ad-hoc builds may lose it.
set -eu

cd "$(dirname "$0")/.."
CONFIG="${1:-release}"
# Release version from the latest vX.Y.Z tag (0.1.0 until the first release), and the commit count as the build
# number. Sparkle compares build numbers, so they must only ever go up.
VERSION="$(git describe --tags --abbrev=0 --match 'v[0-9]*' 2>/dev/null | sed 's/^v//')"
VERSION="${VERSION:-0.1.0}"
BUILD="$(git rev-list --count HEAD 2>/dev/null || echo 1)"
BUNDLE_ID="dev.pastry.Pastry"
# Sparkle: where the update feed lives (a file attached to each GitHub release) and the public half of the key
# that signs updates. The private half is in the maintainer's Keychain; see docs/releasing.md.
FEED_URL="https://github.com/skalidindi/pastry/releases/latest/download/appcast.xml"
SPARKLE_PUBLIC_KEY="KeDFfqsCioi9/6489xVetN6PW2GFqlM60mqIgMMRC44="

swift build -c "$CONFIG"
BIN="$(swift build -c "$CONFIG" --show-bin-path)/Pastry"
CLI="$(swift build -c "$CONFIG" --show-bin-path)/pastry-cli"

APP="build/Pastry.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Pastry"
# The `pastry` command. Helpers/, not MacOS/: "pastry" and "Pastry" would be the same file.
mkdir -p "$APP/Contents/Helpers"
cp "$CLI" "$APP/Contents/Helpers/pastry"
# Sparkle, for updates. This is a non-sandboxed app, so Sparkle's XPC services are not needed.
SPARKLE_FRAMEWORK="$(find .build/artifacts/sparkle -type d -name Sparkle.framework -path '*macos-*' | head -n 1)"
mkdir -p "$APP/Contents/Frameworks"
cp -R "$SPARKLE_FRAMEWORK" "$APP/Contents/Frameworks/"
rm -rf "$APP/Contents/Frameworks/Sparkle.framework/Versions/B/XPCServices" "$APP/Contents/Frameworks/Sparkle.framework/XPCServices"
install_name_tool -add_rpath "@executable_path/../Frameworks" "$APP/Contents/MacOS/Pastry" 2>/dev/null || true
# Resource bundles from Swift packages (KeyboardShortcuts' strings).
for bundle in "$(dirname "$BIN")"/*.bundle; do [ -d "$bundle" ] && cp -R "$bundle" "$APP/Contents/Resources/"; done

# Icons: Assets.car, compiled from the Icon Composer document, for macOS 26+ (Liquid Glass), and
# AppIcon.icns for macOS 14-15. `mise run icon` regenerates both sources.
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
ICON_TMP="$(mktemp -d)"
xcrun actool Resources/AppIcon.icon --compile "$ICON_TMP" --platform macosx --minimum-deployment-target 14.0 \
    --app-icon AppIcon --output-partial-info-plist "$ICON_TMP/partial.plist" >/dev/null
cp "$ICON_TMP/Assets.car" "$APP/Contents/Resources/Assets.car"
rm -rf "$ICON_TMP"

# Strings: compile the catalog to <lang>.lproj/Localizable.strings. `mise run strings` refreshes it.
STRINGS_TMP="$(mktemp -d)"
xcrun xcstringstool compile Resources/Localizable.xcstrings --output-directory "$STRINGS_TMP"
# English strings are their own keys, so the compiler emits nothing until a translation exists.
mkdir -p "$APP/Contents/Resources/en.lproj"
for lproj in "$STRINGS_TMP"/*.lproj; do [ -d "$lproj" ] && cp -R "$lproj" "$APP/Contents/Resources/"; done
# Every language with an lproj, for CFBundleLocalizations in the Info.plist below.
LOCALES=""
for lproj in "$APP"/Contents/Resources/*.lproj; do
    LOCALES="${LOCALES}<string>$(basename "$lproj" .lproj)</string>"
done
rm -rf "$STRINGS_TMP"

cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key><string>en</string>
    <key>CFBundleLocalizations</key><array>${LOCALES}</array>
    <key>CFBundleName</key><string>Pastry</string>
    <key>CFBundleDisplayName</key><string>Pastry</string>
    <key>CFBundleIdentifier</key><string>${BUNDLE_ID}</string>
    <key>CFBundleExecutable</key><string>Pastry</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundleIconName</key><string>AppIcon</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>${VERSION}</string>
    <key>CFBundleVersion</key><string>${BUILD}</string>
    <key>SUFeedURL</key><string>${FEED_URL}</string>
    <key>SUPublicEDKey</key><string>${SPARKLE_PUBLIC_KEY}</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>LSApplicationCategoryType</key><string>public.app-category.productivity</string>
    <key>LSUIElement</key><true/>
    <key>NSHumanReadableCopyright</key><string>Copyright © 2026 Pastry contributors. MIT License.</string>
</dict>
</plist>
EOF

IDENTITY="${PASTRY_SIGN_IDENTITY:-$(security find-identity -v -p codesigning 2>/dev/null |
    sed -n 's/.*"\(Apple Development: .*\)"/\1/p' | head -n 1)}"
# Sign the helper first; signing the app seals it.
if [ -n "$IDENTITY" ]; then
    codesign --force --options runtime --sign "$IDENTITY" "$APP/Contents/Helpers/pastry"
    SPARKLE_B="$APP/Contents/Frameworks/Sparkle.framework/Versions/B"
    codesign --force --options runtime --sign "$IDENTITY" "$SPARKLE_B/Autoupdate"
    codesign --force --options runtime --sign "$IDENTITY" "$SPARKLE_B/Updater.app"
    codesign --force --options runtime --sign "$IDENTITY" "$APP/Contents/Frameworks/Sparkle.framework"
    codesign --force --options runtime --sign "$IDENTITY" "$APP"
else
    echo "No Apple Development certificate found; signing ad-hoc." >&2
    codesign --force --sign - "$APP/Contents/Helpers/pastry"
    codesign --force --sign - "$APP/Contents/Frameworks/Sparkle.framework"
    codesign --force --sign - "$APP"
fi
echo "$APP"
