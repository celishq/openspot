# Peek at an item

A peek is a quick look at the selected item, like Quick Look in Finder. People press `⌘P`, and it shows beside the sheet.

Swatches lists a colour, and its peek shows the colour at full size.

`swatches.spot/spot.toml`:

```toml
main = "swatches.sh"
title = "Swatches"
icon = "paintpalette"

[uses]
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

![The Swatches sheet: one item, Red](../images/swatches-peek.png)

A `box` with `role=peek` is the peek of the block its `parent` names, and its blocks draw only there.
[Boxes](../reference/blocks.md#boxes) says which blocks a peek takes and how large it is.

## Use the peek Openspot draws

An item with no peek of its own still gets one: its whole `text=`, its `url=`, `file=` or colour, with its `title` and
`detail` under it. Draw your own only when that doesn't show what matters.

## Add actions to a peek

A `button` in a peek becomes an action in the item's `⌘K` menu. Paste HEX runs its two `action=` lines in order. Rename
has none, so it runs `swatches.sh rename` with the item's id.

## Show formatted words

To show a note or a long answer with its headings and lists, give a `text` of the peek
[`variant=markdown`](../reference/blocks.md#markdown):

```ini
item=note
title=Groceries

box=note-peek
role=peek
parent=note

text=note-words
parent=note-peek
variant=markdown
value=## Groceries\n\n- [ ] Milk\n- [x] Bread
```

## Preview what people type

Give a `text` field a peek, and `⌘P` shows it while people type. Print the sheet again after each change, and the peek
follows:

```ini
field=note
variant=multiline
value=## Groceries\n\n- [ ] Milk

box=note-preview
role=peek
parent=note

text=note-words
parent=note-preview
variant=markdown
value=## Groceries\n\n- [ ] Milk
```

## Open the peek with the sheet

To show the peek of the selected item as soon as the sheet opens, give the list `peek=true`:

```ini
box=colors
role=list
peek=true
```

## See also

- [Lay out a sheet](a-layout.md) places the blocks of a peek.
- [Keep a timeline](../remember/timeline.md#keep-a-peek-with-an-entry) keeps the peek a spot gives with an entry.
