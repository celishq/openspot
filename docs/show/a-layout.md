# Lay out a sheet

A list isn't always the right shape. You'll build a row for your Wi-Fi: its icon, the network's name and speed, and a
Forget button at the end.

## The spot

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

The sheet shows one row: the Wi-Fi icon in your accent colour, Home with 82 Mb/s under it, and a Forget chip at the
end. Press Forget, and Openspot runs `wi-fi.sh forget`, the action that `[actions.forget]` declares.

## How it works

Each block's first line says its kind, a `box`, a `picture`, a `text` or a `button`, and its id after the `=`.
`box=head` holds each block whose `parent` is `head`, in the order you print them. `box=words` inside it holds the two
`text` blocks in a column, since a box is a column by default.

`class` lays a block out and styles it, with the class names of Tailwind CSS. `flex-row` makes the box a row,
`items-center` centres its blocks, and `gap-2` puts 8 points between them. `grow` lets the words take the free width,
which pushes the chip to the end. `rounded-full` makes the button a chip. Sizes and colours come from the person's
theme: `text-accent` is its accent colour, and `gap-inner` the gap of Openspot's own sheets.
[Classes](../reference/classes.md) lists every class.

A prefix applies a class only in one place or state. `class=rounded-full dark:bg-accent card:hidden` gives the chip the
accent colour in dark mode and hides it on the card; see [Prefixes](../reference/classes.md#prefixes).

## A list beside other blocks

A `box` with `role=list` is the list. Its children can still be searched and pressed:

```ini
box=networks
role=list

item=office
parent=networks
title=Office
detail=54 Mb/s
```

Add these lines after the row above, and a list of one network, Office, shows under it. A frame holds one list at
most; [Boxes](../reference/blocks.md#boxes) has the rest, and [Selected blocks](../reference/blocks.md#selected-blocks)
says which blocks the arrows reach. A `button` whose `parent` is the list acts on the selected row: it shows only in
the row's `⌘K` menu, as on [a list](a-list.md), and not on the sheet.

## Next

- [A value on the card](the-card.md) uses `card:` to put a value on the card.
- [Classes](../reference/classes.md) lists every class and every prefix.
