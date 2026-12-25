<p align="center"><img src="Resources/AppIcon-1024.png" width="128" alt="Pastry app icon, a golden croissant"></p>

<h1 align="center">Pastry</h1>

<p align="center">A free clipboard manager for macOS.<br>Press ⇧⌘V, pick what you copied, and paste it where you were working.</p>

<p align="center">
  <a href="https://pastry.santoshk.me">Website</a> ·
  <a href="https://github.com/skalidindi/pastry/releases">Download</a> ·
  <a href="#install">Install</a> ·
  <a href="#documentation">Documentation</a>
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/dark.png">
    <img src="docs/light.png" alt="The Pastry strip, a row of clipboard cards at the bottom of the screen" width="820">
  </picture>
</p>

Pastry keeps your clipboard history as a strip of cards at the bottom of the screen. It runs from the menu bar, stores everything on your Mac, and has no analytics in the app. It is free and open source under the MIT license. Pastry will always be free, and it stays limited in anything that costs money to run, so there is no hosted cloud, cloud storage, or account.

Pastry is inspired by [Paste](https://pasteapp.io/). If you want a polished, supported app with iPhone and iPad versions, buy Paste. Pastry is a free alternative.

## Features

- Cards for text, code with syntax colors, links with previews, images, files, and colors, each tinted by the app it came from.
- Search with filters for type, app, and date. It also finds text inside images, using on-device recognition.
- Suggested clips, ranked by where you paste, and optional on-device semantic search. See [Suggested clips and search](docs/suggestions-and-search.md).
- Shelves for clips that never expire, and snippets that you jump to with a keyword.
- Paste as plain text or with formatting, with rules for individual apps. Paste several clips as a stack or merge them into one block. Transform text with case, trim, sort, JSON, URL, and Base64 tools.
- Smart actions: open an address in Maps, add a date to Calendar, call a number, track a package, or show a QR code.
- Share any selection with AirDrop and other macOS destinations. See [Sharing](docs/sharing.md).
- Keyboard control: arrows to move, Return to paste, ⇧Return for the other paste mode, ⌘1 to ⌘9 for quick paste, and Space for Quick Look.
- A menu bar menu with capture controls, and an optional list of your last five text clips.
- A read-only `pastry` command and MCP server for AI tools and scripts. It is off by default. See [AI search](docs/ai-search.md) and [Shortcuts and scripts](docs/shortcuts.md).

![Search with filter chips](docs/search.png)

Copies from your iPhone appear too. Apple's Universal Clipboard puts them on your Mac's clipboard, and Pastry records them like any other copy. For that reason there is no iPhone app.

## Install

Pastry needs macOS 14 Sonoma or later.

With [Homebrew](https://brew.sh):

```sh
brew install --cask skalidindi/tap/pastry
```

Or download `Pastry-<version>.zip` from [GitHub Releases](https://github.com/skalidindi/pastry/releases), unzip it, and drag `Pastry.app` to Applications.

To build from source, see [Contributing](CONTRIBUTING.md#build-and-run). If you have Xcode and [mise](https://mise.jdx.dev), `mise run setup` then `mise run install` builds Pastry and installs it to Applications.

### First launch

Pastry releases are ad-hoc signed and are not notarized by Apple. macOS may block the first launch, including after a Homebrew install.

1. Open Pastry from Applications. If macOS says it can't verify the developer, dismiss the alert.
2. If you trust the download and have confirmed its source, open **System Settings → Privacy & Security**. Under Security, click **Open Anyway** for Pastry and confirm. See [Apple's instructions](https://support.apple.com/en-us/102445).
3. Look for the croissant in the menu bar and press ⇧⌘V.
4. For direct pasting, grant Pastry Accessibility access when it asks. You may need to grant it again after an update.

If macOS reports malware or a damaged app, stop and discard that copy. Do not disable Gatekeeper.

## Privacy

Your history stays on your Mac. Pastry has no hosted service, and it never records items that password managers mark as concealed or copies from apps you ignore.

By default it also skips text that contains recognizable private keys, API tokens, authorization headers, and credential assignments. Detection runs locally and can miss a secret or flag ordinary text. Details are in [Privacy and secret protection](docs/privacy.md).

To sync history between Macs, point **Settings → History → Storage** at a folder in iCloud Drive or another service you already use. Pastry does not sync for you, so use the folder on one Mac at a time.

## Settings and configuration

Open Settings from the menu bar icon or with ⌘,. Every setting is also in `~/Library/Application Support/Pastry/config.toml`. Edit it in any editor and Pastry applies the change when you save. See [Settings file](docs/configuration.md).

## Use Pastry with AI tools

Turn on **Settings → Integrations → Allow AI tools to read history**. Access is read-only and runs on your Mac. What a tool reads becomes part of your chat with that AI.

- In Terminal: `pastry search sql --since today`, `pastry recent`, or `pastry get <id>`.
- In Claude Code: run `mise run skill`, or `claude mcp add pastry -- /Applications/Pastry.app/Contents/Helpers/pastry mcp`.
- In Claude Desktop (`~/Library/Application Support/Claude/claude_desktop_config.json`) or Cursor (`~/.cursor/mcp.json`):

  ```json
  { "mcpServers": { "pastry": { "command": "/Applications/Pastry.app/Contents/Helpers/pastry", "args": ["mcp"] } } }
  ```

## Support

- **Bug or idea:** [open an issue](https://github.com/skalidindi/pastry/issues). Include your macOS and Pastry versions, shown at the bottom of the Settings sidebar.
- **⇧⌘V does nothing, or paste does not land:** Pastry needs Accessibility access to press ⌘V for you. Open **Settings → Pasting → Accessibility**, or run **Settings → Advanced → Setup tour**.
- **Pastry is missing from the menu bar:** a menu bar manager may be hiding it. Press ⇧⌘V to check that it is running.
- **Something broke:** attach the log. Run `/usr/bin/log show --last 1h --info --predicate 'subsystem == "dev.pastry.Pastry"'` in Terminal. The log holds versions, counts, and errors, never what you copied.
- **Security problem:** see [SECURITY.md](SECURITY.md).

### Reset or uninstall

Quit Pastry and drag `Pastry.app` to the Trash. To remove its data too, delete the Pastry folder in `~/Library/Application Support`. That folder also holds `config.toml` by default. If you moved your history, **Settings → History → Storage** shows where it lives. To reset preferences, run `defaults delete dev.pastry.Pastry`.

## Documentation

- [Suggested clips and search](docs/suggestions-and-search.md)
- [Sharing](docs/sharing.md)
- [Privacy and secret protection](docs/privacy.md)
- [Settings file](docs/configuration.md)
- [AI search](docs/ai-search.md)
- [Shortcuts and scripts](docs/shortcuts.md)
- [Releasing](docs/releasing.md)

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Changes are listed in [CHANGELOG.md](CHANGELOG.md). AI agents should read [AGENTS.md](AGENTS.md).

## License

MIT. See [LICENSE](LICENSE).
