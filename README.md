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

## Features

Early, but usable. Press ⇧⌘V to open the strip.

- **Rich cards:** text, syntax-colored code, links with previews, full-resolution images, files, and colors, each tinted by the app it came from
- **Fast search:** filter chips for type, app, and date; text inside images is searchable (on-device recognition)
- **Shelves:** colored collections for clips that never expire
- **Paste your way:** plain text or formatted, as a stack in order, or merged into one block; quick transforms (case, trim, sort, JSON, URL, Base64)
- **Snippets:** give a card a keyword (⌘K) and type it in search to jump to it
- **Smart actions:** open addresses in Maps, add dates to Calendar, call numbers, track packages, show a QR code
- **Keyboard first:** arrows, Return to paste, ⇧Return as plain text, ⌘1–⌘9 quick paste, Space for Quick Look
- **Private by default:** skips password managers and concealed items, forgets chosen apps quickly, and keeps your history on your Mac
- **AI search:** a read-only `pastry` command and MCP server, off by default ([design](docs/ai-search.md))

Not planned: an iPhone app. Universal Clipboard already brings iPhone copies to the Mac, where Pastry records them.

## Suggested clips and search

Open **Suggested** next to Clipboard, or press ⌘→ from Clipboard. Pastry ranks recent clips by previous pastes into the front app, the source app and the kind of content. It shows up to five cards. Clipboard keeps its original order. Navigating or hovering over cards stops automatic reordering.

On Macs with Apple Intelligence available, you can turn on **Contextual suggestions** during setup under **Make it yours**. If you haven't chosen yet, the first time Suggested has clips to show, Pastry offers **Enable** and **Not now**. You can change your choice in **Settings → Pasting**.

Contextual suggestions use the on-device Apple Intelligence model (macOS 26 or later). When you open Suggested, Pastry uses Accessibility to read up to 240 UTF-16 units of selected text or text before the cursor in supported fields. It sends short excerpts of up to 20 eligible clips to the local model and accepts only positions in that list. Pastry never saves the field text or captures the screen. If the model or field is unavailable, the regular suggestions still work.

**Semantic search** uses local sentence embeddings to find related text in Clipboard and shelves. For queries of 4–160 characters, up to five related matches can appear below literal matches. It uses short excerpts, honors filters, and depends on the language models available on the Mac. The temporary index is discarded when the strip closes. Disable it in Settings → Pasting for literal search only.

Both features exclude recognized credentials, expiring clips and ignored sources. Detection can miss sensitive content. These settings are independent of the CLI and MCP history permission.

## Sharing

Select one or more cards and click **Share** (⌘S) to choose a macOS destination. ⇧⌘S opens AirDrop directly. Esc closes the picker without changing your selection. Pastry leaves the clipboard alone when preparing a share.

Text clips are joined in selection order. Links, images, and files are passed to macOS individually, including every file in a multi-file copy. Available destinations depend on the items and installed apps.

- Right-click a card and choose **Share As**, or right-click **Share**, for AirDrop and export formats. Text can become a styled image, a file, or a QR code when short enough. Code keeps its indentation.
- Choose **ZIP** to send a mixed selection together. Right-click a shelf and choose **Share Entire Shelf as ZIP** to include every clip on it, even when search is active. ZIPs include files and images, not just references. Folders, symbolic links, and missing files prevent export.

## Install

Pastry requires macOS 14 Sonoma or later. If no release is available yet, use the source build below.

### Download or install with Homebrew

Download `Pastry-<version>.zip` from [GitHub Releases](https://github.com/skalidindi/pastry/releases), unzip it, and drag `Pastry.app` to Applications. Or install from the [Pastry Homebrew tap](https://github.com/skalidindi/homebrew-tap).

```sh
brew install --cask skalidindi/tap/pastry
```

### First launch

**Pastry releases are currently ad-hoc signed and haven’t been notarized by Apple.** macOS may block the first launch, including after a Homebrew install.

1. Open Pastry from Applications. If macOS says it can’t verify the developer, dismiss the alert.
2. If you trust the download and have confirmed its source, open **System Settings → Privacy & Security**. Under Security, click **Open Anyway** for Pastry and confirm. See [Apple’s instructions](https://support.apple.com/en-us/102445).
3. Look for the croissant in the menu bar and press **⇧⌘V**. For direct pasting, grant Pastry Accessibility access when prompted. You may need to grant it again after an update.

If macOS reports malware or a damaged app, stop and discard that copy. Don’t disable Gatekeeper.

### Build from source

Install Xcode and [mise](https://mise.jdx.dev), then run these commands in the repository.

```sh
mise run setup      # once, to install pinned tools and git hooks
mise run install    # build Pastry.app, copy it to /Applications, and launch it
```

Run `mise run install` again to update a source build.

## Support

- **Bug or idea:** [open an issue](https://github.com/skalidindi/pastry/issues). Include your macOS and Pastry versions (bottom of the Settings sidebar).
- **⇧⌘V does nothing, or paste doesn't land:** Pastry needs Accessibility access to press ⌘V for you. Open Settings → Pasting → Accessibility, or run the setup tour from Settings → Advanced → Setup tour.
- **Pastry is missing from the menu bar:** it may be hidden by a menu bar manager. Press ⇧⌘V to check it is running.
- **Something broke:** attach the log. Run `/usr/bin/log show --last 1h --info --predicate 'subsystem == "dev.pastry.Pastry"'` in Terminal. It holds versions, counts, and errors, never what you copied.
- **Security problem:** see [SECURITY.md](SECURITY.md).

### Reset or uninstall

Quit Pastry, then drag `Pastry.app` to the Trash. To remove its data as well, delete the Pastry folder in `~/Library/Application Support` (Settings → History → Storage shows where history lives if you moved it), which also holds `config.toml` by default. Preferences: `defaults delete dev.pastry.Pastry`.

## Settings file

Every setting is also in `~/Library/Application Support/Pastry/config.toml` (Settings → Advanced → Configuration has Open and Show in Finder). Edit it in any editor and Pastry applies the change as soon as you save; change a setting in the app and Pastry rewrites the file. Keep it in your dotfiles to set up a new Mac the same way.

```toml
[general]
open_shortcut = "shift+cmd+v"

[strip]
position = "bottom"   # bottom or top
compact_cards = false

[pasting]
contextual_suggestions = false
semantic_search = true

[privacy]
never_save = ["com.1password.1password"]
skip_secrets = true
skip_likely_passwords = false
clear_secrets = false  # Clear detected secrets after 30 seconds if the clipboard is unchanged.
forget_after = "5m"   # 1m, 5m, or 1h
```

If a line has a problem, Pastry skips it, keeps the rest, and shows the line number under Configuration.

## Secret protection

By default, Pastry skips copied text containing recognizable private keys, API tokens, authorization headers, and credential assignments, even inside longer snippets. Detection runs locally. Concealed copies and ignored apps are skipped before reading text. Settings → Privacy → Secret Protection groups this filter with the optional password heuristic and clipboard timer.

With Skip recognized secrets enabled, Pastry can also clear detected secrets after 30 seconds. This is off by default. Pastry checks that the clipboard still holds the same copy and leaves ignored apps and concealed copies to their owners.

The CLI and MCP server filter matching clips, including older history, even when the history filter is off. Images are withheld while text recognition is pending and when recognized text matches. The image itself stays in local history. Detection can miss secrets or flag ordinary text. Pastry does not inspect file contents or remove previous copies. Use Never save for sensitive apps.

## Let AI tools search your clipboard

Turn on Settings → Integrations → "Allow AI tools to read history". Everything is read-only and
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
