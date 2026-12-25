# Privacy and secret protection

By default, Pastry skips copied text containing recognizable private keys, API tokens, authorization headers, and credential assignments, even inside longer snippets. Detection runs locally. Concealed copies and ignored apps are skipped before reading text. Settings → Privacy → Secret Protection groups this filter with the optional password heuristic and clipboard timer.

With Skip recognized secrets enabled, Pastry can also clear detected secrets after 30 seconds. This is off by default. Pastry checks that the clipboard still holds the same copy and leaves ignored apps and concealed copies to their owners.

The CLI and MCP server filter matching clips, including older history, even when the history filter is off. Images are withheld while text recognition is pending and when recognized text matches. The image itself stays in local history. Detection can miss secrets or flag ordinary text. Pastry does not inspect file contents or remove previous copies. Use Never save for sensitive apps.
