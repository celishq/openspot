# Peek at a row

A peek is a quick preview of what is selected: a row, a card or a chip. You'll build Swatches, a list of colours. Each
row only names its colour, and `⌘P` shows the whole of it beside the sheet, as Quick Look does in Finder. `⌘P` again
or Esc hides it.

## Let Openspot draw it

A row that carries its value can be peeked with no work from your spot:

- `text=` shows the whole text.
- `url=` shows the link and its host.
- `file=` shows the picture, or the file's thumbnail. A `.mov`, `.mp4` or `.m4v` plays muted on a loop once the peek
  is open, and `⌘K` pauses it.
- `icon=#rrggbb` shows the colour.

The row's `title` and `detail` show under it.

## Print the peek with the row

A `box` with `role=peek`, whose `parent` is a row's id, holds the peek of that row. The blocks whose `parent` is the
peek draw in it, and none of them is a part of the sheet. Any block that people can select takes a peek the same way:
a row, and each other block with `selectable=true`; see [Selected blocks](../reference/blocks.md#selected-blocks).

`swatches.spot/spot.toml`:

```text
main = "swatches.sh"
title = "Swatches"
icon = "paintpalette"

[uses]
clipboard = "Copies a colour you pick."
paste = "Pastes a colour into the app you work in."

[actions.rename]
```

`swatches.spot/swatches.sh`:

```text
#!/bin/sh
case "$1" in
  show)
    printf 'item=red\ntitle=Red\ntext=#ff3b30\n\n'
    printf 'box=red-peek\nrole=peek\nparent=red\nclass=flex-col gap-inner\n\n'
    printf 'picture=red-square\nparent=red-peek\nvalue=#ff3b30\n\n'
    printf 'text=red-hex\nparent=red-peek\nvalue=#FF3B30\nclass=font-title\n\n'
    printf 'button=red-rgb\nparent=red-peek\ntitle=Copy RGB\naction=clipboard copy --text "rgb(255 59 48)"\n\n'
    printf 'button=red-paste\nparent=red-peek\ntitle=Paste HEX\naction=clipboard copy --text "#FF3B30"\naction=clipboard paste\n\n'
    printf 'button=rename\nparent=red-peek\ntitle=Rename\n'
    ;;
  rename)
    openspot notify "Renamed $(sed -n 's/^input.openspot.item=//p')."
    ;;
esac
```

Open Swatches, and press `⌘P`. The peek shows the red square over `#FF3B30` in large type. `⌘K` on the row offers
Copy RGB, Paste HEX and Rename.

## Give it actions

A `button` in a peek is an action of its row's `⌘K` menu. An `action=` line of more than one word is one `openspot`
command, written as in Terminal without `openspot`, such as `clipboard copy --text "rgb(255 59 48)"`. Openspot splits
the line into words by the quotes and backslashes of a shell, and starts no shell, so a pipe or a `$()` is only words.

- The lines run one after another. `clipboard paste` reaches the app that was in front before the panel, never Openspot.
- The first line that fails stops the rest and shows its failure.
- Each line runs under the uses of your spot, such as `clipboard` and `paste`, and your spot itself doesn't run.
- A button with no `action=` runs the action of its id with the row, as a button of the sheet does: Rename runs
  `swatches.sh rename` with `input.openspot.item=red`. `[actions.rename]` declares it, since a press runs only a declared
  action. `action=run <binding>.<action>` runs an action of a spot you bind.
- A button whose `parent` names another button of the peek is a row of that button's submenu. A button with children
  opens its submenu and runs nothing itself.

## How it works

- By default, the peek is 340 points wide and up to 380 tall. Content that passes it is cut off.
- It takes `text`, `number`, `picture` and `box` blocks. A class with the `peek:` prefix applies only
  there. A peek that holds none of them shows what Openspot draws.
- A peek whose `parent` names no block that people can select is a fault of the frame.
- [Timeline](../remember/timeline.md#make-the-spot) keeps the peek that a spot gives with an entry.

## Next

- [Lay out a sheet](a-layout.md)
