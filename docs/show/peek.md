# Peek at an item

Swatches lists colours. When you press `⌘P` on one, a peek beside the sheet shows the whole colour, like Quick Look in
Finder.

A peek is a quick look at the selected item, card or attachment. To hide it, people press `⌘P` again or Esc.

Openspot draws a peek for each item from its value. When that isn't enough, your spot prints a peek of its own, with
actions of its own.

## Use the peek Openspot draws

An item with no peek of its own gets one that Openspot draws from its value:

```ini
item=note
title=Note
text=Call the bank before noon.
```

The peek shows the whole `text=`, with the item's `title` and `detail` under it. [Items](../reference/blocks.md#items)
says how it shows a `url=`, a `file=`, a colour and a video.

## Draw a peek of your own

Use your own peek when the item's value doesn't show what matters, such as a colour at full size.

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

When people press `⌘P` on Red, the peek shows the red square over `#FF3B30` in large type.

A `box` with `role=peek` holds the peek of the block its `parent` names, and its blocks draw only there. Any block that
people can select takes a peek this way; see [Selected blocks](../reference/blocks.md#selected-blocks).
[Boxes](../reference/blocks.md#boxes) says which blocks a peek takes and how large it is.

## Add actions to a peek

Once people see a colour, they want to copy it or paste it. A `button` in a peek becomes an action in the item's `⌘K`
menu. On Red, `⌘K` offers Copy RGB, Paste HEX and Rename:

```ini
button=red-paste
parent=red-peek
title=Paste HEX
action=clipboard copy --text "#FF3B30"
action=clipboard paste
```

Each `action=` line runs in order, as [Items](../reference/blocks.md#items) says. Rename has no `action=`, so it runs
`swatches.sh rename` with `input.openspot.item=red`.

## Open the peek with the sheet

People open Swatches to look at colours, so `⌘P` on each one is a key too many. To show the peek of the selected item as
soon as the sheet opens, give the list `peek=true`:

```ini
box=colors
role=list
peek=true
```

`⌘P` still closes it. [Boxes](../reference/blocks.md#boxes) lists every key of a box.

## See also

- [Lay out a sheet](a-layout.md) places the blocks of a peek.
- [Keep a timeline](../remember/timeline.md#keep-a-peek-with-an-entry) keeps the peek a spot gives with an entry.
