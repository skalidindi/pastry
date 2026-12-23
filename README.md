<p align="center"><img src="Resources/AppIcon-1024.png" width="160" alt="Pastry icon: a golden croissant"></p>

# Pastry

A free, native macOS clipboard manager written in Swift. Your clipboard history shows up as a strip of visual cards, with previews for text, images, links, and files.

Pastry is heavily inspired by [Paste](https://pasteapp.io/). If you want a polished, fully supported app with official iPhone and iPad apps, buy Paste. Pastry is a free alternative.

## Free, always

Pastry will always be free. It will also stay limited in anything that costs money to run. There is no hosted cloud, no cloud storage, and no account.

You can still sync if you want to: Settings → History → Storage lets you pick the folder Pastry saves history in, so you can point it at iCloud Drive or any service you already use. Pastry doesn't sync for you. Use the folder on one Mac at a time.

Copies from your iPhone still show up: Apple's Universal Clipboard puts them on your Mac's clipboard, and Pastry records them like any other copy.

![Pastry strip, light](docs/light.png)
![Pastry strip, dark](docs/dark.png)
![Search with filter chips](docs/search.png)

## Status

Early, but usable. Press ⇧⌘V to open the strip.

- Cards for text, code (syntax colored), links (title and preview image), images (full resolution, with size), files (Finder previews), and colors
- Each card shows the app you copied from, tinted with that app's color, and where the clip came from
- Search with filter chips for type, app, and date
- Shelves with colors, plus right-click Add to Shelf, Rename, Edit, Delete, Share
- Quick actions below the selected cards: paste, copy, open, edit, and smart actions like Open in Maps
- Quick Look on Space, link preview in a built-in browser
- Keyboard: arrows, Return to paste, Shift-Return as plain text, ⌘1–⌘9 quick paste, ⌘Z undo
- Skips password managers, items marked concealed, and apps you choose

## Roadmap

Done:

- [x] Clipboard capture (text, images, links, files), skipping password-manager items
- [x] Card strip, search with filter chips, shelves, Quick Look
- [x] Paste into the front app, plain text or with formatting
- [x] Settings with a sidebar, custom shortcut, launch at login, updates, Labs
- [x] A `config.toml` settings file that syncs both ways

Next:

- [x] Clean links: strip tracking parameters (`utm_*`, `fbclid`, …) from copied links (Labs)
- [x] Text in images: on-device text recognition so screenshots are searchable
- [x] Paste stack: copy several things, then paste them one after another in order
- [x] Quick transforms: change case, trim, sort lines, format or minify JSON, URL or Base64 encode, before pasting
- [x] Merge: paste several selected cards as one block with a chosen separator
- [x] Snippets: give a card a keyword (⌘K); typing it in search puts that card first
- [x] Smart ordering: clips that suit the app you're in come first (Labs)
- [x] Smart actions: add dates to Calendar, open addresses in Maps, call numbers, track UPS and USPS packages, copy colors as code
- [x] "Copied from" links: cards copied in Safari or Chromium browsers show the site and can reopen the page
- [x] AI search, part 1: a read-only `pastry` command plus a Claude Code skill, off by default ([design](docs/ai-search.md))
- [x] AI search, part 2: an MCP server (`pastry mcp`) for Claude Desktop, Cursor, and other MCP apps
- [x] Strip at the top of the screen, compact cards
- [x] Forget quickly: copies from chosen apps (banking, one-time codes) leave history after a few minutes
- [x] Import and export history (Settings → History)
- [x] Keep pictures for less time than everything else (Settings → History)
- [x] Show a text clip or link as a QR code, to scan with a phone (right-click a card)
- [x] Copy diagnostics for bug reports (Settings → General)

Not planned: an iPhone app. Universal Clipboard already brings iPhone copies to the Mac, where Pastry records them.

## Install

Requires macOS 14 or later, Xcode, and [mise](https://mise.jdx.dev).

```sh
mise run setup      # once: install pinned tools and git hooks
mise run install    # build Pastry.app, copy it to /Applications, and launch it
```

Pastry lives in the menu bar. Press ⇧⌘V to open it. Run `mise run install` again to update.

## Support

- **Bug or idea:** [open an issue](https://github.com/skalidindi/pastry/issues). Include your macOS and Pastry versions (bottom of the Settings sidebar).
- **⇧⌘V does nothing, or paste doesn't land:** Pastry needs Accessibility access to press ⌘V for you. Open Settings → General → Accessibility, or run the setup tour from Settings → General → Setup tour.
- **Pastry is missing from the menu bar:** it may be hidden by a menu bar manager. Press ⇧⌘V to check it is running.
- **Something broke:** attach the log. Run `/usr/bin/log show --last 1h --info --predicate 'subsystem == "dev.pastry.Pastry"'` in Terminal. It holds versions, counts, and errors, never what you copied.
- **Security problem:** see [SECURITY.md](SECURITY.md).

### Reset or uninstall

Quit Pastry, then drag `Pastry.app` to the Trash. To remove its data as well, delete the Pastry folder in `~/Library/Application Support` (Settings → History → Storage shows where history lives if you moved it), which also holds `config.toml` by default. Preferences: `defaults delete dev.pastry.Pastry`.

## Settings file

Every setting is also in `~/Library/Application Support/Pastry/config.toml` (Settings → General → Configuration has Open and Show in Finder). Edit it in any editor and Pastry applies the change as soon as you save; change a setting in the app and Pastry rewrites the file. Keep it in your dotfiles to set up a new Mac the same way.

```toml
[general]
open_shortcut = "shift+cmd+v"

[strip]
position = "bottom"   # bottom or top
compact_cards = false

[privacy]
never_save = ["com.1password.1password"]
forget_after = "5m"   # 1m, 5m, or 1h
```

If a line has a problem, Pastry skips it, keeps the rest, and shows the line number under Configuration.

## Let AI tools search your clipboard

Turn on Settings → General → "Allow AI tools to read history". Everything is read-only and
runs on your Mac; what a tool reads becomes part of your chat with that AI.

- Terminal and scripts: `pastry search sql --since today`, `pastry recent`, `pastry get <id>`.
- Claude Code: `mise run skill`, or `claude mcp add pastry -- /Applications/Pastry.app/Contents/Helpers/pastry mcp`.
- Claude Desktop (`~/Library/Application Support/Claude/claude_desktop_config.json`) or Cursor (`~/.cursor/mcp.json`):

  ```json
  { "mcpServers": { "pastry": { "command": "/Applications/Pastry.app/Contents/Helpers/pastry", "args": ["mcp"] } } }
  ```

## Build

```sh
swift build
swift run Pastry            # menu bar app, ⇧⌘V to open
swift run Pastry --demo     # opens with sample data
swift run Pastry --snapshot out.png [--dark] [--search]   # render the UI to a PNG
```

Pasting into other apps needs Accessibility access (System Settings → Privacy & Security → Accessibility). Without it, Return copies the item and you press ⌘V yourself.

## Development

Install [mise](https://mise.jdx.dev) and Xcode, then:

```sh
mise run setup     # pinned SwiftLint, Tuist, and Lefthook, plus git hooks
mise run verify    # lint, build, unit and snapshot tests, render the UI to build/snapshots
mise run e2e       # end-to-end UI tests in the real app
mise tasks         # everything else
```

| Tool | Job |
|---|---|
| mise | Pins tool versions and runs tasks (`mise.toml`) |
| swift-format | Formatting (`.swift-format`) |
| SwiftLint | Code smells (`.swiftlint.yml`) |
| Lefthook | Runs format and lint checks before each commit |
| Swift Testing | Unit tests |
| swift-snapshot-testing | Pixel snapshots of the strip, light and dark |
| Tuist | Generates the Xcode project from `Project.swift` |
| XCUITest | End-to-end tests that launch the app and drive it |
| GitHub Actions | CI on every push and pull request |

AI agents: see [AGENTS.md](AGENTS.md) and the verify skill in `.claude/skills/verify/SKILL.md`, which has the agent render the UI and inspect the images.

## Credits

Pastry reads and borrows patterns from [Pesty](https://github.com/momenbasel/pesty) (MIT). Thanks to its author.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Changes are listed in [CHANGELOG.md](CHANGELOG.md).

## License

MIT. See [LICENSE](LICENSE).
