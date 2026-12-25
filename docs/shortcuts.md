# Shortcuts and scripts

Pastry has no Shortcuts actions of its own. You can still read your history from the Shortcuts app, or from any script, with the `pastry` command. Access is read-only: a shortcut can read a clip but cannot paste one.

## Turn on access

Open **Settings → Integrations** and turn on **Allow AI tools to read history**. The same switch controls the command line, the MCP server, and Shortcuts. While it is off, `pastry` prints an error and reads nothing.

## Example: get your latest clip

`pastry recent --limit 1` prints one line: the first 8 characters of the clip's id, its kind, a preview, and when it was copied. `pastry get <id>` prints the full text, link, or file paths for that id.

In the Shortcuts app:

1. Create a shortcut and add the **Run Shell Script** action.
2. Set **Shell** to `zsh` and **Pass Input** to `to stdin`, with no input.
3. Paste this script:

   ```sh
   pastry=/Applications/Pastry.app/Contents/Helpers/pastry
   "$pastry" get "$("$pastry" recent --limit 1 | cut -c1-8)"
   ```

4. Add actions after it that use the result. For example, **Change Case** or **Show Result**.

## Other commands

```sh
pastry search sql --since today        # words and filters, newest first
pastry search --kind link --limit 5    # filters alone work too
pastry recent --limit 10 --json        # machine-readable output
pastry shelves                         # shelf names, one per line
```

`pastry --help` lists every option.

## Limits

- Shortcuts cannot paste into the front app through Pastry. To paste, use Pastry's strip.
- Clips from "forget quickly" apps and recognized secrets follow the same rules as the AI tools. See [Privacy and secret protection](privacy.md).
