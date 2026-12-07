# Show a value on the card

A card can show a value of your spot, such as the free space on your Mac, so people see it each time they open the
panel.

The card shows a line of words under your spot's title by default. A block with a `card:` class can show in its place,
such as a ring. The same value can also show in the menu bar.

## Show a line on the card

Use a line when the value reads best as words. Disk shows the free space under its title.

`disk.spot/spot.toml`:

```toml
main = "disk.sh"
title = "Disk"
icon = "internaldrive"

[on]
"openspot.panel.open" = true
every = 300
```

`disk.spot/disk.sh`:

```sh
#!/bin/sh
case "$1" in
  show | every)
    free=$(df -h / | awk 'NR==2 {print $4}')
    printf 'frame=\ndetail=%s free\n\nitem=free\ntitle=%s free\n' "$free" "$free"
    ;;
esac
```

<!-- card: wide -->
![The Disk card: the disk icon, Disk, and 256Gi free under it](../images/show-a-value.png)

The first block, `frame=`, is the frame's head, not an item. It holds what the card shows. The card always shows your
spot's icon and title. A `detail` in the head replaces the line under the title, and a `title` replaces the title.
[The head](../reference/blocks.md#the-head) lists every key of the head.

## Keep the value fresh

A value on the card goes stale unless your spot runs again. Disk's `[on]` table runs it on its own:

```toml
[on]
"openspot.panel.open" = true
every = 300
```

It runs `show` each time the panel opens, and `every` every 300 seconds. [`[on]`](../reference/spot-toml.md#on) lists
each key.

## Show a block on the card

Use a block when the value reads better as a picture, such as a ring. Give the block a class with the `card:` prefix:

```ini
frame=

number=used
title=Disk
value=58
max=100
unit=%
variant=ring
class=card:flex menubar:flex
```

The card shows a ring, 58% full. Without `variant`, it shows `58%` as words. If the card shows several blocks, the
frame's first block leads. [Numbers](../reference/blocks.md#numbers) lists every key of a number.

## Show a block at one size

People choose each card's size in Arrange:

- `small` is one cell.
- `wide` is two cells side by side, the default.
- `square` is two by two.
- `strip` is four in a row.
- `large` is four by two.

Each size is also a prefix. To show a ring only on a square or large card, write:

```ini
class=hidden square:flex large:flex
```

[Prefixes](../reference/classes.md#prefixes) lists every prefix.

## Show it in the menu bar

Use the menu bar when people want the value in sight while they work. Add `"menubar"` to
[`places`](../reference/spot-toml.md#places):

```toml
places = ["card", "menubar"]
```

People can then turn on Show in the menu bar in your spot's Settings. The menu bar shows your spot's icon, or each
block with `menubar:flex`, like the ring above. A ring shows as a small ring, a `variant=series` as its last 8 bars,
and an item as its title after a dot of its `color`.

## Know what a press of the card does

Pressing the card is the same as pressing Return. If the card shows a `type=bool` field, pressing it flips the field.

## See also

- [Lay out a sheet](a-layout.md) places blocks on the card and the sheet.
- [Run every minute or on a schedule](../react/on-a-schedule.md) keeps the value fresh.
- [Answer as people type](../react/typing.md) shows your items in the panel's search.
