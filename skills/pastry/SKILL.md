---
name: pastry
description: Search the user's Mac clipboard history in Pastry. Use when the user refers to something they copied earlier ("the SQL I copied yesterday", "that link from Slack", "the error I copied"), or asks what's on or was on their clipboard.
---

# Pastry clipboard history

`pastry` is a read-only command for the user's clipboard history in Pastry, a macOS clipboard manager.

## Commands

| Goal | Command |
|---|---|
| Find clips containing all the words | `pastry search <words…> --json` |
| Narrow it down | add `--kind text\|link\|image\|file\|color`, `--app Safari`, `--shelf Work`, `--since yesterday` (also `today`, `2h`, `3d`, `1w`, `2026-12-20`), `--limit 10` |
| Most recent clips | `pastry recent --limit 10 --json` |
| Full content of one clip | `pastry get <id>` (the first 8 characters of the id are enough) |
| Shelf names | `pastry shelves` |

Example: the user says "fix the SQL query I copied this morning".

1. `pastry search select --since today --json` returns matches with `id`, `kind`, `app`, `copied` (ISO 8601), and a one-line `preview`.
2. `pastry get 3f9a12c4` prints the full query.

Images print their file path, then any text Pastry recognized in them. Files print their paths.

## Rules

- Search first, then `get` only the clips you need. Don't dump the whole history.
- Clipboard history is private. Quote only what the task needs.
- If the command says history access is off, tell the user to turn on Pastry Settings → Integrations → "Allow AI tools to read history". Don't look for `history.json` another way.
- If `pastry` isn't found, it's at `/Applications/Pastry.app/Contents/Helpers/pastry`.
