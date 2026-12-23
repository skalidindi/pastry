# Pastry

A free, native macOS clipboard manager in Swift and SwiftUI, inspired by Paste. Menu bar app; ⇧⌘V opens a strip of cards at the bottom of the screen.

## Commands

Tools are pinned in `mise.toml`. Tasks run with `mise run <task>`; `mise tasks` lists them.

| Task | Command |
|---|---|
| Install pinned tools and git hooks | `mise run setup` |
| Build | `mise run build` |
| Unit and snapshot tests | `mise run test` |
| Format / lint | `mise run format` / `mise run lint` |
| Render the UI to PNGs | `mise run snapshots` |
| Generate the Xcode project | `mise run generate` (Tuist, from `Project.swift`) |
| End-to-end UI tests (once before merging) | `mise run e2e` |
| Run with sample data | `mise run demo` |
| Build `Pastry.app` without Xcode | `mise run app` |
| Install to /Applications and relaunch | `mise run install` |
| Re-render the app icon | `mise run icon` |
| Refresh the string catalog | `mise run strings` |
| Link the Claude Code skill | `mise run skill` |
| Everything before "done" | `mise run verify`, then follow `.claude/skills/verify/SKILL.md` |

## Layout

- `Sources/Pastry/Model`: `Clip`, `ClipStore` (history, pinboards, persistence in a SQLite file in Application Support), and parsers for colors, links, and code.
- `Sources/Pastry/Capture`: `ClipboardMonitor` polls `NSPasteboard.changeCount`.
- `Sources/Pastry/Services`: paste, global hotkey (Carbon), app icons and header colors, image thumbnails, link previews.
- `Sources/Pastry/Design`: the shared look: `Theme` (colors and card sizes), `Tokens` (`Radius`, `Typography`, `Colors`), `Components` (`cardSurface`, `Dialog`, button styles, `Flash`), and `Glass`. Reach for these before writing a new background, border, radius, or button style.
- `Sources/Pastry/UI`: `StripModel` (search, filters, selection), `StripView`, `ClipCard`, and `PanelController` (non-activating panel, keyboard, Quick Look).
- `Sources/Pastry/Settings`: `Preferences` (UserDefaults), the settings window (`SettingsView`, one file per pane, shared rows and the shortcut recorder in `SettingsComponents`), launch at login, and the config file: `ConfigFile` maps settings to `config.toml`, `TOML` parses the subset it uses, and `ConfigSync` keeps the two in step.
- `Sources/Pastry/Debug`: sample data and the `--snapshot` renderer.
- `Sources/PastryCLI`: the read-only `pastry` command, and `pastry mcp`, an MCP server over stdio (`MCPServer.swift`). It decodes `history.json` on its own, without the app's model types, so keep its field names in sync with `Clip`. Bundled as `Pastry.app/Contents/Helpers/pastry`. `skills/pastry/SKILL.md` teaches AI tools to use it.
- `Tools/IconRenderer`: the app icon, a layered croissant drawn in SwiftUI. `mise run icon` writes `Resources/AppIcon.icon` (the Icon Composer document, the source of truth), plus `AppIcon.icns` (macOS 14-15) and `AppIcon-1024.png` (README) rendered from it with Apple's `ictool`; commit all three. Builds compile the `.icon` with `actool`. Preview Dark, Clear, and Tinted in Icon Composer, which ships inside Xcode.
- `Tests/PastryTests`: Swift Testing unit tests, plus pixel snapshots via swift-snapshot-testing.
- `UITests`: XCUITest end-to-end tests, run through the Tuist project in `Project.swift`.

## Debugging

Pastry logs to the macOS unified log (`Sources/Pastry/Services/Log.swift`), never to a file.

```sh
/usr/bin/log stream --level debug --predicate 'subsystem == "dev.pastry.Pastry"'     # live
/usr/bin/log show --last 1h --info --predicate 'subsystem == "dev.pastry.Pastry"'   # afterward
```

Use the full path: in zsh, plain `log` is a builtin. Add `AND category == "storage"` (or `app`, `config`, `updates`) to narrow it. A bug report with no log: ask for the command above. History that doesn't survive a relaunch usually shows a `storage` error. The log never holds clip content, so a missing detail is by design, not a bug.

## Rules

- Reserve `mise run e2e` for one final run immediately before merging unless explicitly requested. Use `mise run verify` for routine checks. The UI suite interrupts the running app and changes the clipboard.

- The strip panel is non-activating, so the app the user was in stays in front and receives the paste. Don't activate Pastry when showing it.
- The `pastry` command stays read-only and refuses to run unless Settings → Integrations → "Allow AI tools to read history" is on.
- Never record items marked `org.nspasteboard.ConcealedType` or `TransientType`, or anything from an ignored app.
- Pastry stays free and serverless. No hosted backend, accounts, or paid services. Pastry has no sync of its own; Universal Clipboard brings iPhone copies to the Mac. Users who want history elsewhere can point Settings → History → Storage (`storage_path` in config.toml) at a folder in iCloud Drive or another service they already use. Don't build cloud features or a default cloud location.
- View-local state uses `Box` with `@StateObject`, not `@State`, so the app builds with Command Line Tools alone. Revisit once CI and all contributors have Xcode.
- Every setting a user can change belongs in `PastryConfig` (`ConfigFile.swift`) too, so `config.toml` stays complete. Add the key to `toml()`, `read(_:base:)`, `Preferences.config`, and `apply(_:)`, and cover it in `ConfigFileTests`.
- User-facing text goes through `Resources/Localizable.xcstrings` (English source; translations: es, zh-Hans, fr, de, ja, pt-BR, ko, ru). A new string needs all eight translations, and `LocalizationTests` fails until they exist and keep the placeholders. To add a language, add its translations to the catalog; `bundle.sh` picks it up. SwiftUI literals localize on their own; for other strings use `String(localized:)`. Components take `LocalizedStringKey` (`SettingsRow(verbatim:)` for data such as app names). Run `mise run strings` after adding text. Icon-only buttons need an `accessibilityLabel`. Header colors must keep white text at 4.5:1 (`AppAppearance.readable`).
- Dependencies, each for a reason: Sparkle (updates; `Updater.swift`, `scripts/appcast.sh`, `docs/releasing.md`) and KeyboardShortcuts (the open shortcut: registration and the recorder; `OpenShortcut.swift`). `Preferences.openShortcut` stays the value `config.toml` reads and writes, and KeyboardShortcuts holds the live hot key. Don't add a package for something small; say why a new one earns its place.
- Logging is `Log.app/storage/config/updates` (`os.Logger`, subsystem `dev.pastry.Pastry`). Log failures that would otherwise be silent. Never log what the user copied: no clip text, file names, or URLs.
- `swift-format` owns layout; SwiftLint owns code smells. Don't hand-format.
- Any UI change: run `mise run snapshots` and look at the PNGs before calling it done. If the change is intended, re-record references with `mise run snapshots-record`.
