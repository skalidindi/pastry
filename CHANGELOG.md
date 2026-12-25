# Changelog

All notable changes to Pastry. The format follows [Keep a Changelog](https://keepachangelog.com), and versions follow [Semantic Versioning](https://semver.org).

## [Unreleased]

## [0.3.0] - 2026-12-24

### Added

- Per-app paste rules: Settings → Pasting has "Always plain text" and "Always keep formatting" lists. Return follows the front app's rule, and ⇧Return does the opposite. Also `plain_text_apps` and `formatted_apps` in `config.toml`.
- An optional Recent list in the menu bar menu (Settings → General, off by default). It shows your last five text clips and copies one when you click it. Also `menu_recent_clips` in `config.toml`.
- Releases include a disk image (`Pastry-<version>.dmg`) with an Applications shortcut, next to the zip.
- [Shortcuts and scripts](docs/shortcuts.md): how to read your history from the Shortcuts app with the `pastry` command.

## [0.2.0] - 2026-12-23

### Added

- Suggested clips: open **Suggested** next to Clipboard (⌘→) to see up to five clips ranked by earlier pastes into the front app, the source app, and the kind of content.
- Semantic search: on-device sentence embeddings add related clips below literal matches.
- Optional contextual suggestions with the on-device Apple Intelligence model (macOS 26 or later), chosen during setup or the first time Suggested has clips.

### Changed

- Updated KeyboardShortcuts to 3.1.0 and Sparkle to 2.11.1.

## [0.1.0] - 2026-12-23

First public release.

### Added

- Clipboard strip on ⇧⌘V with cards for text, links, code, colors, images, and files.
- Shelves, search with filters, Quick Look, paste as plain text, and paste stacks.
- First-run setup tour, re-runnable from Settings.
- History in one SQLite file, in a folder you choose (Settings → History → Storage).
- `config.toml` for every setting, and the read-only `pastry` command with an MCP server for AI tools.
- Privacy options: skip the next copy, never-save pasteboard types, hide the strip from screen sharing.
- Animations and sound effects, each with a switch.
- Labs: shrink saved images (HEIC).
- Updates through Sparkle (Check for Updates in the menu and Settings), with signed update feeds.
- A shortcut recorder that warns when macOS or another app already uses the keys.
- Nine languages: English, Spanish, Simplified Chinese, French, German, Japanese, Brazilian Portuguese, Korean, and Russian.
- "Keep pictures for": forget pictures sooner than the rest of history (`keep_images_for` in `config.toml`).
- Show any text clip or link as a QR code (right-click a card).
- Copy diagnostics (Settings → General): versions, counts, and recent log lines, never what you copied.
- Logging to the macOS unified log (subsystem `dev.pastry.Pastry`), with no clip content.
