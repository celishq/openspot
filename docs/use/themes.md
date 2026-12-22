# Change the look of Openspot

A theme sets how Openspot looks: its colours, glass, sizes, type and motion, the picture under your spots, its material
and your stickers. It can also give one spot, or one size of its card, a look of its own.

To use a theme, open Themes in the panel and press Return on one, or click one in Settings › Appearance. Openspot comes
with built-in themes, such as `Openspot`, `Openspot Liquid` and `Dracula`.

## Dress it in a photo

In Settings › Appearance, click Add Picture… under Surface. Openspot guesses its material, such as soft fur or liquid
water, and wears it. Then change the part of the photo that shows, its material and its sliders.

Openspot keeps each picture and sticker you add in your library, so you find them again in every theme you make. A theme
wears a copy of its own, so when you move a picture of the library to the Trash, the themes that wear it stay as they are.

## Give one spot a look of its own

Click its card in the preview, then change its colours, material, picture or stickers. You change the size
of its card that you see on the panel. For another size, click that size, and for every size, choose All Sizes. A spot
shows what the panel shows until you change it, and a size shows what its spot shows. To take a look away, reset it.

## Place a sticker

Click a sticker under Stickers, or add one from your Mac. You can also drag a file onto the
preview: a photo becomes the picture, and a cut-out picture or a GIF becomes a sticker where you drop it. It goes to what
you edit: the panel, a spot, or one size of it. While Stickers is open, each file becomes a sticker.

- To move a sticker, drag it, or press the arrow keys. To change its size, pinch, and to turn it, rotate on the trackpad.
- To delete a sticker, click it, then press ⌫ or click its cross.
- To let a sticker go, click outside it.
- To rename a sticker, click its name under On This Look, or right-click it and choose Rename.

## Write a theme

A theme is a folder whose `theme.toml` holds only the values you want to change.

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

Every key a theme leaves out keeps the value of `Openspot`. `[dark]` and `[light]` each hold the colours for one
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

- A colour is `#RRGGBB`, `#RRGGBBAA`, or a colour of the Mac: `accent`, `green`, `orange` or `red`.
- If `openspot theme reload` can't read a value, it prints a line about it and keeps the look as it was.

## The picture and the stickers of a theme

`[surface]` holds the picture under your spots and its material, and each `[[sticker]]` is one sticker. Both name a file
of the theme's `pictures` folder:

```toml
[surface]
picture = "snow.png"
material = "soft"
fluffiness = 0.6

[[sticker]]
picture = "eyes.gif"
part = "cards"
x = 0.5
y = 0
size = 64
small = { x = 0.5, y = 0.2, size = 40 }
large = { hidden = true }
```

| Key                                         | Section       | Is                                                             |
| ------------------------------------------- | ------------- | -------------------------------------------------------------- |
| `picture`                                   | `[surface]`   | The picture under the spots.                                   |
| `material`                                  | `[surface]`   | `flat`, the picture alone, which is the default, `soft`, `hard` or `liquid`. |
| `lay`                                       | `[surface]`   | `panel`, once over the panel, which is the default, `cards`, over each card, or `pieces`, a piece on each. |
| `x`, `y`, `zoom`, `colour`, `dim`           | `[surface]`   | The part of the picture that shows, its colour from `0` to `2`, and the shade under the words from `0` to `1`. Each material adds its own numbers, such as `fluffiness` of `soft`. |
| `picture`, `part`, `x`, `y`, `size`         | `[[sticker]]` | Its file, where it lies, `field`, `cards` or `panel`, its place across and down from `-0.5` to `1.5`, and its size in points from `8` to `400`. |
| `rotation`, `opacity`, `mirror`, `depth`, `hidden` | `[[sticker]]` | How it is drawn. `depth` is `front`, `inside` or `behind`. |
| `small`, `wide`, `square`, `strip`, `large` | `[[sticker]]` | Its `x`, `y`, `size` and `hidden` on a card of that size.      |

## The look of one spot

A file of the theme's `spots` folder holds what differs on one spot, and one with a size holds what differs on that size:

```text
Winter.theme/
  theme.toml               the whole panel
  spots/weather.toml       only Weather
  spots/weather@strip.toml only the strip card of Weather
  pictures/                the pictures and stickers of the theme
```

Each key a file leaves out comes from the level above: a size takes it from its spot, a spot from the panel, and the
panel from `Openspot`. The file takes the keys of `[surface]`, except `lay`, its own `[[sticker]]` list, and these:

| Key                               | Section             | Is                                                         |
| --------------------------------- | ------------------- | ---------------------------------------------------------- |
| `text`, `selection`, `background` | `[dark]`, `[light]` | The colours of the card.                                   |
| `bare`                            | `[surface]`         | `true` to show no picture, also when the panel has one.    |
| `stickers`                        | the top of the file | `false` to show no sticker, also when the panel has some.  |

A spot with a picture of its own takes nothing else of the panel's `[surface]`.

## Keep more than one theme

Each theme is a folder, `themes/<name>.theme`, in your
config folder. Your library is in `library` beside it. To list your themes, make a new one, or switch to another, run:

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
| `openspot theme edit`                      | Opens the theme in use in Settings › Appearance.                      |
| `openspot theme set <key> <value>`        | Sets one key of the theme in use, such as `dark.ink "#FFFFFF"`.        |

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
