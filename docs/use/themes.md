# Change the look of Openspot

A theme sets the colours, glass, sizes, type and motion of Openspot.

To use a theme, open Themes in the panel and press Return on one, or click one in Settings › Appearance. Openspot comes
with built-in themes, such as `Openspot`, `Openspot Liquid` and `Dracula`.

## Make your own theme

A theme is a file that holds only the values you want to change.

1. To open the file of the theme you use, run `openspot theme open`. The first time, it opens a copy of `Openspot`.
2. Change the values you want. This file gives Openspot the look of Dracula:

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

3. To see your change, reload the theme:

```sh
openspot theme reload
```

## The keys of a theme

The Dracula file changes 11 values. A theme has three sections. `[dark]` and `[light]` each hold the colours for one
appearance of the Mac, and `[look]` holds the choices for both:

| Key                   | Section             | `Openspot`               | Is                                                       |
| --------------------- | ------------------- | ------------------------ | -------------------------------------------------------- |
| `background`          | `[dark]`, `[light]` | `#000000`, `#FFFFFF`     | The colour of the panel, which tints the glass and the windows. |
| `ink`                 | `[dark]`, `[light]` | `#FFFFFF`, `#1C1C1C`     | The colour of text and glyphs.                           |
| `accent`              | `[dark]`, `[light]` | `accent`                 | The colour of a selection and each chosen state.         |
| `highlight`           | `[dark]`, `[light]` | the `ink`                | The colour of the search field, the keys and a filled card. |
| `good`, `warn`, `bad` | `[dark]`, `[light]` | `green`, `orange`, `red` | The colours of a value that is fine, needs a look, or failed. |
| `glass`               | `[look]`            | `regular`                | `clear` shows what is behind the panel, and `regular` frosts it. |
| `backdrop`            | `[look]`            | `blur`                   | `blur` blurs what is behind the panel, `tint` lays the `background` over it, and `veil` does both. |
| `reach`               | `[look]`            | `tiles`                  | `tiles` lays the backdrop around the tiles, and `screen` covers the screen. |
| `corner`              | `[look]`            | `26`                     | The corner of a card in points, which every other corner follows. |
| `density`             | `[look]`            | `1`                      | A factor on every gap and padding: `0.5` is tight, `1.5` is roomy. |
| `type`                | `[look]`            | `13`                     | The size of the text in points, which other text follows. |
| `speed`               | `[look]`            | `1`                      | A factor on the speed of every motion: `2` is twice as fast. |

- A key that a theme leaves out keeps the value of `Openspot`.
- A colour is `#RRGGBB`, `#RRGGBBAA`, or a colour of the Mac: `accent`, `green`, `orange` or `red`.
- If `openspot theme reload` can't read a value, it prints a line about it and keeps the look as it was.

## Keep more than one theme

You can keep as many themes as you like and switch between them. Each one is a folder, `themes/<name>.theme`, in your
config folder, with its `theme.toml` inside. To list your themes, make a new one, or switch to another, run:

```sh
openspot theme list
openspot theme new
openspot theme use "Openspot copy"
```

| Command                                   | Does                                                                   |
| ----------------------------------------- | ---------------------------------------------------------------------- |
| `openspot theme use <name>`               | Draws Openspot with a theme.                                           |
| `openspot theme new`                      | Makes `Theme 2`, then `Theme 3`, and uses it.                          |
| `openspot theme duplicate [name]`         | Copies the theme in use, or the named one, as `<name> copy`.           |
| `openspot theme rename <name> <new name>` | Renames a theme.                                                       |
| `openspot theme delete <name>`            | Moves a theme to the Trash.                                            |
| `openspot theme open [name]`              | Opens the file of the theme in use, or the named one.                  |

You can't change a built-in theme. To change one, duplicate it.

## Set a value exactly

Openspot works out every other value of its look from the keys of a theme. When it works out a value you don't want,
set that value exactly, for example to make windows square. Put a colour or a strength in `[dark]` or `[light]`, and a size,
a time or the backdrop in `[advanced]`:

```toml
[dark]
solid = "#FF79C6"
fill = 0.12

[advanced]
window-corner = 6
column-gap = 6
press-bounce = 0
```

| Key                                                                 | Section             | Sets                                                   |
| ------------------------------------------------------------------- | ------------------- | ------------------------------------------------------ |
| `solid`, `on-solid`, `glyph-on-solid`                               | `[dark]`, `[light]` | A filled card, its text and its glyph.                 |
| `glass-tint`, `corner-fill`, `window`                               | `[dark]`, `[light]` | The tint of the glass, the fill behind a corner button, and a window. |
| `confirm`                                                           | `[dark]`, `[light]` | The words of an action that deletes. |
| `backdrop-tint`, `card-shadow`                                      | `[dark]`, `[light]` | The colour of the backdrop's `tint` and `veil`, and of the shadow under the glass. |
| `fill`, `selected`, `disc`, `chip`, `control`, `track`, `secondary` | `[dark]`, `[light]` | Strengths of the `ink` from 0 to 1, such as the fill of a card. |
| `menu-dim`                                                          | `[dark]`, `[light]` | How much of each other card shows while the ⌘K menu is open, from 0 to 1. |
| `cell`, `glyph`, `list-row`, `menu-row`                             | `[advanced]`        | The sizes of a panel cell, a glyph, an item and a menu item, in points. |
| `column-gap`, `row-gap`, `padding`, `list-row-gap`, `menu-padding`  | `[advanced]`        | The gaps and paddings in points.                       |
| `window-corner`, `media-corner`, `mark-corner`                      | `[advanced]`        | The corners of a window, a picture and a corner mark.  |
| `title`, `body`, `detail`, `input`                                  | `[advanced]`        | The sizes of the text in points.                       |
| `grow`, `shrink`, `move`, `fade-in`, `fade-out`, `press`, `settle`  | `[advanced]`        | The time of each motion in seconds.                    |
| `grow-bounce`, `move-bounce`, `press-bounce`                        | `[advanced]`        | The bounce of a grow, a move and a press, from 0 to 1. |
| `pressed-scale`, `lifted-scale`, `focused-scale`                    | `[advanced]`        | The scale of a card in each state.                     |
| `backdrop-blur`, `halo-size`, `halo-padding`, `card-shadow-size`    | `[advanced]`        | The blur of the backdrop, how far its halo and the shadow reach. |
| `backdrop-ease`, `halo-roundness`, `halo-inset`                     | `[advanced]`        | How slowly the blur starts across the halo, how fast its corner rounds, and how far under the tiles it reaches full strength. |

A value that follows another also follows an exact one. For example, an exact `solid` gives `on-solid` a colour that
reads well on it.
