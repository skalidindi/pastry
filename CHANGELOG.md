# Changelog

All notable changes to Pastry. The format follows [Keep a Changelog](https://keepachangelog.com), and versions follow [Semantic Versioning](https://semver.org).

## [Unreleased]

First public release, not yet tagged.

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
