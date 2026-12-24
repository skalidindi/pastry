# Contributing

Thanks for helping. For anything bigger than a small fix, open an issue first so we can agree on the approach before you write code.

## Setup

```sh
mise run setup    # pinned tools and git hooks
mise run verify   # lint, build, tests, snapshots
```

Full command list and project layout: [AGENTS.md](AGENTS.md).

## Build and run

```sh
swift build
swift run Pastry            # menu bar app, ⇧⌘V to open
swift run Pastry --demo     # opens with sample data
swift run Pastry --snapshot out.png [--dark] [--search]   # render the UI to a PNG
```

Pasting into other apps needs Accessibility access (System Settings → Privacy & Security → Accessibility). Without it, Return copies the item and you press ⌘V yourself.

## Commands and tools

```sh
mise run e2e       # end-to-end UI tests in the real app
mise tasks         # every task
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

## Before you open a pull request

- `mise run verify` passes.
- UI change: run `mise run snapshots`, look at the PNGs in `build/snapshots/`, and re-record references with `mise run snapshots-record` if the change is intended.
- New user-facing text goes through the string catalog: run `mise run strings` and commit `Resources/Localizable.xcstrings`. Pastry ships in English, Spanish, Simplified Chinese, French, German, Japanese, Brazilian Portuguese, Korean, and Russian; add translations for the new text, or say in the pull request which languages are missing. The translations are machine-made and were checked by a second pass, not by native speakers, so corrections are welcome: open an issue or edit `Resources/Localizable.xcstrings`.
- New setting: add it to `config.toml` too (see AGENTS.md, Rules).
- Formatting is automatic: `mise run format`.

## Debugging

Pastry logs to the macOS unified log. See "Debugging" in [AGENTS.md](AGENTS.md) for the commands. Log failures that would otherwise be silent, and never what the user copied.

## Principles

Pastry stays free and serverless: no hosted backend, accounts, or paid services. The strip panel never activates Pastry, so the app you were in keeps the paste.

Report security problems privately: see [SECURITY.md](SECURITY.md).
