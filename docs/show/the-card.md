# A value on the card

You'll build Disk: the free space on your Mac, right on its card, so you see it each time you open the panel.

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

`[on]` tells Openspot when to run your script without being asked: `show` each time the panel opens, and `every`
every 300 seconds. Both print the same thing here. [Run every minute or on a schedule](../react/on-a-schedule.md) has
the rest.

The first block starts with `frame=`. It is the frame's head, not a row, and it holds what the card shows. The card
always shows your spot's icon and title. `detail` in the head replaces the line under the title, and a `title` there
would replace the title too; see [The head](../reference/blocks.md#the-head).

A press on the card does what Return does. When the card shows a field of `type=bool`, a press flips it.

## Show a block on the card

Give a block a class with the `card:` prefix, and the card draws it in place of the line:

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

The card shows a ring, 58% full. Without `variant`, it shows `58%` as words. When the card shows more than one block,
the first block of the frame leads.

People choose each card's size in Arrange: `small`, one cell and the default, `wide`, two cells side by side,
`square`, two by two, `strip`, four in a row, or `large`, four by two. Each size is a prefix too, so
`class=hidden square:flex large:flex` shows a ring only on a square or a large card. [Prefixes](../reference/classes.md#prefixes)
lists them all.

## The menu bar

Write `"menubar"` in [`places`](../reference/spot-toml.md#keys), and people can turn on Show in the menu bar in your
spot's Settings. With no `menubar:` class, the menu bar shows your spot's icon. A block with `menubar:flex`, as the
number above has, shows next to the clock: a small ring for a ring, the last 8 bars of a `variant=series`, or the title
of a row after a dot of its `color`.

To answer in the panel's search, see [Answer as people type](../react/typing.md).

## Next

- [Lay out a sheet](a-layout.md) places blocks on the card and the sheet.
- [Run every minute or on a schedule](../react/on-a-schedule.md) keeps the value fresh.
