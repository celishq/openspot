# A value on the card

You'll build Disk. It shows the free space on your Mac right on its card, so you see it each time you open the panel.

## The spot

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
<!-- draw: df() { printf 'Filesystem Size Used Avail\n/dev/disk 994Gi 738Gi 256Gi\n'; }; . "$EXAMPLE" -->
![The Disk card: the disk icon, Disk, and 256Gi free under it](../images/show-a-value.png)

The card shows Disk, with the free space under it.

## How it works

`[on]` runs your script on its own: `show` each time the panel opens, and `every` every 300 seconds. See
[Run every minute or on a schedule](../react/on-a-schedule.md).

The first block, `frame=`, is the frame's head, not a row. It holds what the card shows. The card always shows your
spot's icon and title. A `detail` in the head replaces the line under the title, and a `title` replaces the title. See
[The head](../reference/blocks.md#the-head).

Pressing the card is the same as pressing Return. If the card shows a `type=bool` field, pressing it flips the field.

## Show a block on the card

To draw a block on the card in place of the line, give it a class with the `card:` prefix:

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
frame's first block leads.

People choose each card's size in Arrange: `small` (one cell, the default), `wide` (two side by side), `square` (two
by two), `strip` (four in a row) or `large` (four by two). Each size is also a prefix, so
`class=hidden square:flex large:flex` shows a ring only on a square or large card. See [Prefixes](../reference/classes.md#prefixes).

## The menu bar

Add `"menubar"` to [`places`](../reference/spot-toml.md#keys), and people can turn on Show in the menu bar in your
spot's Settings. The menu bar shows your spot's icon, or each block with `menubar:flex`, like the number above. A ring
shows as a small ring, a `variant=series` as its last 8 bars, and a row as its title after a dot of its `color`.

To answer in the panel's search, see [Answer as people type](../react/typing.md).

## Next

- [Lay out a sheet](a-layout.md) places blocks on the card and the sheet.
- [Run every minute or on a schedule](../react/on-a-schedule.md) keeps the value fresh.
