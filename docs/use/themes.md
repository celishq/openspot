# Change the look of Openspot

A theme sets the colours, glass, sizes, type and motion of Openspot.

## Choose a theme

To use a theme, click it in Settings › Appearance, or search for Themes and press Return on one.

## Make your own theme

To have your coding agent make one, search for Themes, and choose New theme…. Describe the look, press Copy prompt, and paste it
into your agent.

To make it yourself:

1. Select a theme in Themes, press `⌘K`, and choose Duplicate.
2. Press `⌘K` on the copy, and choose Open file.
3. Change the values you want. This file gives Openspot the look of Dracula:

```toml
[dark]
background = "#282A36"
ink = "#F8F8F2"
accent = "#BD93F9"
highlight = "#FF79C6"

[light]
background = "#FFFBEB"
ink = "#1F1F1F"
accent = "#644AC9"
highlight = "#A3144D"

[look]
glass = "regular"
backdrop = "tint"
corner = 20
```

4. To see the change, run:

```sh
openspot theme reload
```

[The keys of a theme](../reference/theme-keys.md) lists every value. What your file leaves out keeps the look of the theme Openspot.

## Rename or delete a theme

To rename or delete a theme of yours, select it in Themes, press `⌘K`, and choose Rename or Move to Trash.
