#!/bin/sh
# Writes the Sparkle update feed for a release zip: build/release/appcast.xml, one item for the newest version.
# The release workflow attaches it to the GitHub release; Pastry reads it from releases/latest/download/appcast.xml.
#
#   scripts/appcast.sh build/release/Pastry-0.1.0.zip 0.1.0
#
# The zip is signed with the private update key from your Keychain (made by Sparkle's generate_keys), or from the
# file named in $SPARKLE_KEY_FILE (CI writes the SPARKLE_PRIVATE_KEY secret there). The build number comes from
# the app inside the zip, so the feed always matches what Sparkle compares against.
set -eu

cd "$(dirname "$0")/.."
ZIP="${1:?usage: scripts/appcast.sh <zip> <version>}"
VERSION="${2:?usage: scripts/appcast.sh <zip> <version>}"
SIGN=".build/artifacts/sparkle/Sparkle/bin/sign_update"
[ -x "$SIGN" ] || { echo "Run 'swift package resolve' first: $SIGN is missing." >&2; exit 1; }

if [ -n "${SPARKLE_KEY_FILE:-}" ]; then
    SIGNATURE="$("$SIGN" -p --ed-key-file "$SPARKLE_KEY_FILE" "$ZIP")"
else
    SIGNATURE="$("$SIGN" -p "$ZIP")"
fi
PUBLIC_KEY="$(unzip -p "$ZIP" 'Pastry.app/Contents/Info.plist' | plutil -extract SUPublicEDKey raw -o - -)"
swift scripts/verify-update.swift "$ZIP" "$PUBLIC_KEY" "$SIGNATURE"
LENGTH="$(stat -f %z "$ZIP")"
BUILD="$(unzip -p "$ZIP" 'Pastry.app/Contents/Info.plist' | plutil -extract CFBundleVersion raw -o - -)"
URL="https://github.com/skalidindi/pastry/releases/download/v$VERSION/$(basename "$ZIP")"

cat > "$(dirname "$ZIP")/appcast.xml" <<XML
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
    <channel>
        <title>Pastry</title>
        <item>
            <title>Pastry $VERSION</title>
            <pubDate>$(LC_ALL=C date -u "+%a, %d %b %Y %H:%M:%S +0000")</pubDate>
            <sparkle:version>$BUILD</sparkle:version>
            <sparkle:shortVersionString>$VERSION</sparkle:shortVersionString>
            <sparkle:minimumSystemVersion>14.0</sparkle:minimumSystemVersion>
            <sparkle:releaseNotesLink>https://github.com/skalidindi/pastry/releases/tag/v$VERSION</sparkle:releaseNotesLink>
            <enclosure url="$URL" type="application/octet-stream" sparkle:edSignature="$SIGNATURE" length="$LENGTH" />
        </item>
    </channel>
</rss>
XML
echo "$(dirname "$ZIP")/appcast.xml"
