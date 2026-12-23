#!/usr/bin/env bash
# Refresh Resources/Localizable.xcstrings from the strings in Sources/Pastry.
# SwiftUI literals (Text("..."), Button("...")) and String(localized:) are picked up by the compiler.
set -euo pipefail
cd "$(dirname "$0")/.."

OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT
touch Sources/Pastry/*.swift   # force a recompile so every file emits its strings
swift build --product Pastry -Xswiftc -emit-localized-strings -Xswiftc -emit-localized-strings-path -Xswiftc "$OUT" >"$OUT/build.log" 2>&1 || { cat "$OUT/build.log"; exit 1; }

CATALOG=Resources/Localizable.xcstrings
[ -f "$CATALOG" ] || printf '{\n  "sourceLanguage" : "en",\n  "strings" : {},\n  "version" : "1.0"\n}\n' > "$CATALOG"

FILES=()
while IFS= read -r f; do FILES+=(--stringsdata "$f"); done < <(grep -l '"source" *: *"[^"]*/Sources/Pastry/' "$OUT"/*.stringsdata)
xcrun xcstringstool sync "$CATALOG" "${FILES[@]}"
echo "$CATALOG: $(xcrun xcstringstool print "$CATALOG" | wc -l | tr -d ' ') strings"
