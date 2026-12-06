# Peek at an item

A peek is a quick preview of the selected item, card or attachment, like Quick Look in Finder. `⌘P` shows it beside the
sheet, and `⌘P` again or Esc hides it. You'll build Swatches, a list of colours whose peek shows the whole colour.

## The spot

`swatches.spot/spot.toml`:

```toml
main = "swatches.sh"
title = "Swatches"
icon = "paintpalette"

[uses]
clipboard = "Copies a colour you pick."
paste = "Pastes a colour into the app you work in."

[actions.rename]
```

`swatches.spot/swatches.sh`:

```sh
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

![The Swatches sheet: one item, Red](../images/swatches-peek.png)

Open Swatches and press `⌘P`. The peek shows the red square over `#FF3B30` in large type. `⌘K` on the item offers
Copy RGB, Paste HEX and Rename.

## How it works

A `box` with `role=peek` holds the peek of the item its `parent` names, and its blocks draw only there. Any block that
people can select takes a peek this way; see [Selected blocks](../reference/blocks.md#selected-blocks). A `parent` that
names no such block is a fault of the frame.

A peek takes `text`, `number`, `picture` and `box` blocks, and a `peek:` class applies only there. It's 340 points wide
and up to 380 tall by default, and the rest is cut off.

A `button` in a peek becomes an action in the item's `⌘K` menu. Its `action=` lines run as
[Items](../reference/blocks.md#items) says, and `clipboard paste` reaches the app in front before the panel, never
Openspot. With no `action=`, Rename runs `swatches.sh rename` with `input.openspot.item=red`.

An item without a peek of these blocks gets one that Openspot draws from its value: the whole `text=`, the link and host
of a `url=`, the image or thumbnail of a `file=`, or the colour of `icon=#rrggbb`. A `.mov`, `.mp4` or `.m4v` plays
muted on a loop once the peek is open, and `⌘K` pauses it. The item's `title` and `detail` show under it.

The [Timeline](../remember/timeline.md#make-the-spot) keeps the peek a spot gives with an entry.

## Next

- [Lay out a sheet](a-layout.md)
