# Lay out a sheet

When a list isn't the right shape, such as an icon, two lines of words and a button in one row, you lay out the blocks
yourself. A `box` groups blocks, and `class` sets how each one looks and where it sits.

Wi-Fi shows your network in one row.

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
cat <<'FRAME'
frame=
class=gap-inner

box=head
class=flex-row items-center gap-2

picture=wifi
parent=head
value=wifi
class=text-accent

box=words
parent=head
class=grow

text=name
parent=words
value=Home

text=speed
parent=words
value=82 Mb/s
class=text-secondary

button=forget
parent=head
title=Forget
class=rounded-full
FRAME
```

![The Wi-Fi sheet: one row, the Wi-Fi icon, Home with 82 Mb/s under it, and a Forget chip](../images/lay-out-a-sheet.png)

The box `head` holds each block whose `parent` is `head`, in the order you print them.
[Boxes](../reference/blocks.md#boxes) lists every key of a box.

## Place and style the blocks

A class has the name it has in Tailwind CSS. In the box, `flex-row` makes a row, `items-center` centres its blocks, and
`gap-2` puts 8 points between them. `grow` takes the free width, which pushes the button to the end, and `rounded-full`
makes the button a chip.

Sizes and colours, such as `text-accent`, come from the theme people choose. [Classes](../reference/classes.md) lists
every class.

A prefix limits a class to one place or mode. To give the chip the accent colour in dark mode and hide it on the card, write:

```ini
class=rounded-full dark:bg-accent card:hidden
```

## Put a list beside other blocks

A `box` with `role=list` is a list that people search and press, below or beside the rest:

```ini
box=networks
role=list

item=office
parent=networks
title=Office
detail=54 Mb/s
```

A `button` whose `parent` is the list acts on the selected item.
[Selected blocks](../reference/blocks.md#selected-blocks) says which other blocks the arrow keys reach.

## See also

- [Show a value at a glance](the-card.md) uses `card:` to put a block on the card.
- [Show people how to start](how-to-start.md) fills a sheet that has nothing in it yet.
- [Classes](../reference/classes.md) lists every class and every prefix.
