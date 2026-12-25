# Settings file

Every setting is also in `~/Library/Application Support/Pastry/config.toml` (Settings → Advanced → Configuration has Open and Show in Finder). Edit it in any editor and Pastry applies the change as soon as you save; change a setting in the app and Pastry rewrites the file. Keep it in your dotfiles to set up a new Mac the same way.

```toml
[general]
open_shortcut = "shift+cmd+v"
menu_recent_clips = false   # list your last five text clips in the menu bar menu

[strip]
position = "bottom"   # bottom or top
compact_cards = false

[pasting]
plain_text_by_default = false
plain_text_apps = ["com.apple.Terminal"]   # always paste plain text into these apps
formatted_apps = ["com.apple.mail"]       # always keep formatting in these apps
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
