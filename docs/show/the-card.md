# Show a value at a glance

Your spot's card is what people see each time they open the panel, before they press anything. It's the place for one
value worth a glance, such as the free space on a disk.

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

The first block, `frame=`, is the [head](../reference/blocks.md#the-head) of the frame, and its `detail` is the line under
the title. `[on]` keeps the value fresh: Openspot runs `show` each time the panel opens, and `every` every 300 seconds.

## Show a ring on the card

How full the disk is reads better as a ring. Print a block, and give it a class with the `card:` prefix:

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

Each [size](../reference/spot-toml.md#size) of a card is a prefix too, so `class=hidden square:flex large:flex` shows the
ring only on a square or a large card. [Prefixes](../reference/classes.md#prefixes) lists every one.

## Show it in the menu bar

To let people keep the value in sight while they work, add `"menubar"` to
[`places`](../reference/spot-toml.md#places):

```toml
places = ["card", "menubar"]
```

People then turn on Show in the menu bar in your spot's Settings. The menu bar shows each block with `menubar:flex`, like
the ring above.

## Show the card only when it has something

A card can wait out of sight until it has news. A `frame=` with no `title`, `detail` or `icon`, and no block after it, takes
no room on the panel. Build shows its card only while a build has failed:

`build.spot/spot.toml`:

```toml
main = "build.sh"
title = "Build"
icon = "hammer"

[on]
"openspot.panel.open" = true
```

`build.spot/build.sh`:

```sh
#!/bin/sh
printf 'frame=\n'
failed=$(cat "$HOME/.build-failed" 2>/dev/null) || exit 0
printf 'title=%s failed\n' "$failed"
```

To change the card's height with what it shows, print `rows` on [the head](../reference/blocks.md#the-head).

## Show pages on the card

When your spot has several things to show, give each one a page. A `box` with `role=stack` makes each `box` in it a page,
and `←`, `→` and a swipe turn them:

`builds.spot/spot.toml`:

```toml
main = "builds.sh"
title = "Builds"
icon = "hammer"

[on]
"openspot.panel.open" = true

[actions.approve]
```

`builds.spot/builds.sh`:

```sh
#!/bin/sh
. "$OPENSPOT_SH"
case "$1" in
  show)
    cat <<'FRAME'
frame=
class=gap-inner

box=builds
role=stack
class=card:flex

box=b412
parent=builds
class=gap-inner

text=t412
parent=b412
value=Promote build 412?

button=approve
parent=b412
title=Promote
shortcut=cmd+return

box=b413
parent=builds

text=t413
parent=b413
value=Build 413 passed
FRAME
    ;;
  approve) echo "Promoting $(value openspot.item)" >&2 ;;
esac
```

`⌘` Return presses Promote while its page shows, and `approve` gets the page's id, `b412`.
[Boxes](../reference/blocks.md#boxes) has the rules of a stack.

## See also

- [Lay out a sheet](a-layout.md) places blocks on the card and the sheet.
- [Run every minute or on a schedule](../react/on-a-schedule.md) keeps the value fresh.
- [Prefixes](../reference/classes.md#prefixes) style a block for one place, such as the hint.
