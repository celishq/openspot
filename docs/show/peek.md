# Peek at an item

A peek is a quick look at the selected item, like Quick Look in Finder. People press `⌘P`, and the whole value shows
beside the sheet. Openspot draws a peek for each item, and your spot can draw its own.

The examples on this page come from Swatches, a spot that lists colours and shows each one at full size in its peek.
Each section shows only the lines it adds, and [the whole spot](#the-whole-spot) is at the end.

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

Use your own peek when the item's value doesn't show what matters, such as a colour at full size. Print a `box` with
`role=peek` after the item, and the blocks it holds:

```sh part
box=red-peek
role=peek
parent=red
class=flex-col gap-inner

picture=red-square
parent=red-peek
value=#ff3b30

text=red-hex
parent=red-peek
value=#FF3B30
class=font-title
```

![The Swatches sheet: one item, Red](../images/swatches-peek.png)

When people press `⌘P` on Red, the peek shows the red square over `#FF3B30` in large type.

A `box` with `role=peek` holds the peek of the block its `parent` names, and its blocks draw only there. Any block that
people can select takes a peek this way; see [Selected blocks](../reference/blocks.md#selected-blocks).
[Boxes](../reference/blocks.md#boxes) says which blocks a peek takes and how large it is.

## Add actions to a peek

Once people see a colour, they want to copy it or paste it. A `button` in a peek becomes an action in the item's `⌘K`
menu. On Red, `⌘K` offers Copy RGB, Paste HEX and Rename:

```sh part
button=red-paste
parent=red-peek
title=Paste HEX
action=clipboard copy --text "#FF3B30"
action=clipboard paste
```

Each `action=` line runs in order, as [Items](../reference/blocks.md#items) says. Rename has no `action=`, so it runs
`swatches.sh rename` with `input.openspot.item=red`. The script reads the item with `value`, from the
[shell helper](../reference/protocol.md#the-shell-helper):

```sh part
rename)
  openspot notify "Renamed $(value openspot.item)."
  ;;
```

## Open the peek with the sheet

People open Swatches to look at colours, so `⌘P` on each one is a key too many. To show the peek of the selected item as
soon as the sheet opens, give the list `peek=true`:

```ini
box=colors
role=list
peek=true
```

`⌘P` still closes it. [Boxes](../reference/blocks.md#boxes) lists every key of a box.

## The whole spot

<details>
<summary>Swatches</summary>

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
. "$OPENSPOT_SH"
case "$1" in
  show)
    cat <<EOF
item=red
title=Red
text=#ff3b30

box=red-peek
role=peek
parent=red
class=flex-col gap-inner

picture=red-square
parent=red-peek
value=#ff3b30

text=red-hex
parent=red-peek
value=#FF3B30
class=font-title

button=red-rgb
parent=red-peek
title=Copy RGB
action=clipboard copy --text "rgb(255 59 48)"

button=red-paste
parent=red-peek
title=Paste HEX
action=clipboard copy --text "#FF3B30"
action=clipboard paste

button=rename
parent=red-peek
title=Rename
EOF
    ;;
  rename)
    openspot notify "Renamed $(value openspot.item)."
    ;;
esac
```

</details>

## See also

- [Lay out a sheet](a-layout.md) places the blocks of a peek.
- [Keep a timeline](../remember/timeline.md#keep-a-peek-with-an-entry) keeps the peek a spot gives with an entry.
