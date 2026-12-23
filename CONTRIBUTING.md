# Contributing

Thanks for helping. For anything bigger than a small fix, open an issue first so we can agree on the approach before you write code.

## Setup

```sh
mise run setup    # pinned tools and git hooks
mise run verify   # lint, build, tests, snapshots
```

Full command list and project layout: [AGENTS.md](AGENTS.md).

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
