# Lay out a sheet

When a list isn't the right shape, such as a status row with an icon, two lines of words and a button, you lay out the
blocks yourself. A `box` groups blocks, and `class` sets how each one looks and where it sits.

The examples on this page come from Wi-Fi, a spot that shows your network in one row: its icon, its name and speed, and
a Forget button at the end.

## Put blocks in a row

Use a row when a few blocks belong side by side, such as an icon, a name and a button.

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

The box `head` holds each block whose `parent` is `head`, in the order you print them, and `box=words` stacks its two
`text` blocks. [Boxes](../reference/blocks.md#boxes) lists every key of a box.

## Place and size the blocks

A box only groups its blocks. `class` lays out a block with the names of Tailwind CSS. The row of Wi-Fi takes three:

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

So far, the chip looks the same everywhere it shows. A prefix limits a class to one place or state. To give the chip the
accent colour in dark mode and hide it on the card, write:

```ini
class=rounded-full dark:bg-accent card:hidden
```

[Prefixes](../reference/classes.md#prefixes) lists every prefix.

## Put a list beside other blocks

The row shows the network you're on, and the other networks fit best in a list under it. A `box` with `role=list` is
that list, and people can still search and press its children:

```ini
box=networks
role=list

item=office
parent=networks
title=Office
detail=54 Mb/s
```

When you add these lines after the row of Wi-Fi, a list with one network, Office, shows under it.
[Selected blocks](../reference/blocks.md#selected-blocks) says which blocks the arrow keys reach.

A `button` whose `parent` is the list acts on the selected item. [Buttons](../reference/blocks.md#buttons) says where a
button shows.

## See also

- [Show a value on the card](the-card.md) uses `card:` to put a value on the card.
- [Show a list](a-list.md) prints the items of a list.
- [Classes](../reference/classes.md) lists every class and every prefix.
