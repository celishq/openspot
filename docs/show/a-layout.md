# Lay out a sheet

A list isn't always the right shape. A layout places your blocks in rows and columns instead.

You lay out a sheet with two tools. A `box` holds other blocks, and `class` sets how each block looks and where it
sits. A list can still sit among them.

## Put blocks in a row

Use a row when a few blocks belong side by side, such as an icon, a name and a button. Wi-Fi shows a row for your
network: its icon, the network's name and speed, and a Forget button at the end.

`wi-fi.spot/spot.toml`:

```toml
main = "wi-fi.sh"
title = "Wi-Fi"
icon = "wifi"

[actions.forget]
```

`wi-fi.spot/wi-fi.sh`:

```sh
#!/bin/sh
printf 'frame=\nclass=gap-inner\n\nbox=head\nclass=flex-row items-center gap-2\n\n'
printf 'picture=wifi\nparent=head\nvalue=wifi\nclass=text-accent\n\n'
printf 'box=words\nparent=head\nclass=grow\n\n'
printf 'text=name\nparent=words\nvalue=Home\n\ntext=speed\nparent=words\nvalue=82 Mb/s\nclass=text-secondary\n\n'
printf 'button=forget\nparent=head\ntitle=Forget\nclass=rounded-full\n'
```

![The Wi-Fi sheet: one row, the Wi-Fi icon, Home with 82 Mb/s under it, and a Forget chip](../images/lay-out-a-sheet.png)

The sheet shows the Wi-Fi icon in your accent colour, Home with 82 Mb/s under it, and a Forget chip at the end. When
people press Forget, Openspot runs `wi-fi.sh forget`, the action that `[actions.forget]` declares.

Each block's first line gives its kind and its id, such as `box=head`. The box holds each block whose `parent` is
`head`, in the order you print them. A box is a column by default, so `box=words` stacks its two `text` blocks.
[Boxes](../reference/blocks.md#boxes) lists every key of a box.

## Place and size the blocks

`class` lays out a block with the names of Tailwind CSS. The row of Wi-Fi takes three:

```ini
box=head
class=flex-row items-center gap-2
```

`flex-row` makes the box a row, `items-center` centres its blocks, and `gap-2` puts 8 points between them. In the
words, `grow` takes the free width, which pushes the chip to the end. [Classes](../reference/classes.md) lists every
class.

## Style a block

The same `class` key styles a block. Its sizes and colours come from the theme people choose:

```ini
button=forget
parent=head
title=Forget
class=rounded-full
```

`rounded-full` makes the button a chip. `text-accent` is the theme's accent colour, and `gap-inner` is the gap of
Openspot's own sheets.

## Style a block for one place or mode

A prefix limits a class to one place or state. To give the chip the accent colour in dark mode and hide it on the card,
write:

```ini
class=rounded-full dark:bg-accent card:hidden
```

[Prefixes](../reference/classes.md#prefixes) lists every prefix.

## Put a list beside other blocks

A list can sit among other blocks, such as under a row. A `box` with `role=list` is the list, and its children can still be
searched and pressed:

```ini
box=networks
role=list

item=office
parent=networks
title=Office
detail=54 Mb/s
```

When you add these lines after the row of Wi-Fi, a list with one network, Office, shows under it. A frame holds one
list at most. [Selected blocks](../reference/blocks.md#selected-blocks) says which blocks the arrow keys reach.

A `button` whose `parent` is the list acts on the selected item. As on [a list](a-list.md), it shows only in the item's
`⌘K` menu, not on the sheet.

## See also

- [Show a value on the card](the-card.md) uses `card:` to put a value on the card.
- [Show a list](a-list.md) prints the items of a list.
- [Classes](../reference/classes.md) lists every class and every prefix.
