# Suggested clips and search

Open **Suggested** next to Clipboard, or press ⌘→ from Clipboard. Pastry ranks recent clips by previous pastes into the front app, the source app and the kind of content. It shows up to five cards. Clipboard keeps its original order. Navigating or hovering over cards stops automatic reordering.

On Macs with Apple Intelligence available, you can turn on **Contextual suggestions** during setup under **Make it yours**. If you haven't chosen yet, the first time Suggested has clips to show, Pastry offers **Enable** and **Not now**. You can change your choice in **Settings → Pasting**.

Contextual suggestions use the on-device Apple Intelligence model (macOS 26 or later). When you open Suggested, Pastry uses Accessibility to read up to 240 UTF-16 units of selected text or text before the cursor in supported fields. It sends short excerpts of up to 20 eligible clips to the local model and accepts only positions in that list. Pastry never saves the field text or captures the screen. If the model or field is unavailable, the regular suggestions still work.

**Semantic search** uses local sentence embeddings to find related text in Clipboard and shelves. For queries of 4–160 characters, up to five related matches can appear below literal matches. It uses short excerpts, honors filters, and depends on the language models available on the Mac. The temporary index is discarded when the strip closes. Disable it in Settings → Pasting for literal search only.

Both features exclude recognized credentials, expiring clips and ignored sources. Detection can miss sensitive content. These settings are independent of the CLI and MCP history permission.
