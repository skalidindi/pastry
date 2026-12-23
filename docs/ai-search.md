# AI search

Let AI tools you already use, such as Claude, Cursor, or anything that speaks MCP, search your Pastry history. Pastry
doesn't ship its own model; it gives your AI tools a private, read-only way in.

## Example

You ask Claude: "Find the SQL query I copied yesterday and fix the join."

1. Claude calls `search_clipboard(query: "SELECT", kind: "code", since: "yesterday")`.
2. Pastry returns matches:
   ```json
   [{ "id": "a1f…", "kind": "code", "app": "DataGrip", "copied": "2026-12-21T15:42:00Z",
      "preview": "SELECT u.id, o.total FROM users u JOIN orders…" }]
   ```
3. Claude calls `get_clip("a1f…")` for the full text and fixes the query.

## Status

- Built: the `pastry` command (`search`, `recent`, `get`, `shelves`), the Settings switch, and a Claude Code skill
  in `skills/pastry`. `mise run install` links the command into `~/.local/bin`; `mise run skill` links the skill
  into `~/.claude/skills`.
- Built: `pastry mcp`, with `search_clipboard`, `list_recent`, `get_clip`, and `list_shelves`. It speaks both the
  2026-07-28 protocol (`server/discover`, per-request `_meta`) and the older `initialize` handshake. The Settings
  switch is checked on every tool call, so turning it off takes effect without restarting the AI app.

## Design

- A `pastry` command inside the app bundle (`Contents/Helpers/pastry`, since `MacOS/pastry` would clash with
  `MacOS/Pastry` on case-insensitive disks), so there is nothing extra to install.
  - `pastry search <words>`, `pastry recent`, `pastry get <id>` for Terminal and scripts.
  - `pastry mcp` runs an MCP server over stdio. Claude Code setup:
    `claude mcp add pastry -- /Applications/Pastry.app/Contents/MacOS/pastry mcp`
- MCP tools, all read-only:
  - `search_clipboard(query, kind?, app?, since?, limit?)`: matches with id, kind, app, time, and a short preview.
  - `list_recent(limit?)`
  - `get_clip(id)`: full text, link, or file paths. Images return their file path.
  - `list_shelves()`, and `shelf` as a search filter.
- Reads `history.sqlite` or legacy `history.json` directly, so it works when Pastry isn't running. It looks in the default `~/Library/Application Support/Pastry`, or the folder chosen in Settings → History → Storage.
- Privacy: a Settings switch, "Allow AI tools to read history" (Integrations), off by default. The command refuses to answer
  while it's off. Settings → Privacy → Secret Protection controls what enters local history.
  The CLI and MCP server independently filter recognized secrets, images awaiting text recognition, and copies
  waiting to be forgotten. Detection is best effort and does not inspect file contents.

## Later

- A write tool (`copy_to_clipboard`) behind a second switch.
- Opening the strip pre-filtered to what the AI found.
