# Show a value on the card

Your spot's card is what people see each time they open the panel, before they press anything. It's the place for one
value worth a glance, such as the free space on a disk or the minutes to a meeting.

The examples on this page come from Disk, a spot that shows the free space on your Mac on its card.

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

The first block, `frame=`, is the frame's head. Its `detail` is the line under your spot's title on the card.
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

Free space reads well as words. How full the disk is reads better as a picture, such as a ring at 58%. For a value like
that, print a block and give it a class with the `card:` prefix:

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

The card shows a ring, 58% full. [Numbers](../reference/blocks.md#numbers) lists every key of a number.

## Show a block at one size

People choose each card's size in Arrange, and each [size](../reference/spot-toml.md#size) is also a prefix. To show a
ring only on a square or large card, write:

```ini
class=hidden square:flex large:flex
```

[Prefixes](../reference/classes.md#prefixes) lists every prefix.

## Show the card only when it has something

A card can wait out of sight until it has news, such as a build that needs you. A frame whose head holds no `title`,
`detail` or `icon`, with no block after it, takes no room on the panel, and the cards after it close up. An open sheet of
the spot closes. Arrange shows the card as a dashed outline, so that people can still move it.

`build.spot/spot.toml`:

```toml
main = "build.sh"
title = "Build"
icon = "hammer"
size = ["strip", "large"]

[on]
"openspot.panel.open" = true
```

`build.spot/build.sh`:

```sh
#!/bin/sh
case "$1" in
  show)
    failed=$(cat "$HOME/.build-failed" 2>/dev/null)
    if [ -z "$failed" ]; then
      printf 'frame=\n'
      exit 0
    fi
    printf 'frame=\nrows=2\n\ntext=failed\nclass=card:flex\nvalue=%s failed\n' "$failed"
    ;;
esac
```

The list in [`size`](../reference/spot-toml.md#size) keeps the card four cells wide, and `rows=2` on the head makes it
two rows high while a build has failed. The card grows from nothing when the file appears, the next time the panel
opens.

## Show pages on the card

When your spot has several things to show, such as builds that wait for you, give each one a page. A `box` with
`role=stack` makes each `box` inside it a page, and the card shows one page at a time, with a dot for each.

`builds.spot/spot.toml`:

```toml
main = "builds.sh"
title = "Builds"
icon = "hammer"

[on]
"openspot.panel.open" = true
every = 60

[actions.approve]
title = "Promote"

[actions.reject]
title = "Cancel"
```

`builds.spot/builds.sh`:

```sh
#!/bin/sh
case "$1" in
  show | every)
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
class=font-title
value=Promote build 412?

text=left412
parent=b412
class=hidden hint:flex
value=9m left

button=reject
parent=b412
title=Cancel
shortcut=backspace

button=approve
parent=b412
title=Promote
shortcut=cmd+return
data.build=412

box=b413
parent=builds

text=t413
parent=b413
class=font-title
value=Build 413 passed
FRAME
    ;;
  approve)
    build=$(sed -n 's/^input\.openspot\.item\.data\.build=//p')
    echo "Promoting build $build" >&2
    ;;
esac
```

- `←` and `→` turn the pages while the card is selected, and leave the stack at its ends. A swipe and a click on a dot
  turn them too.
- `⌘` Return presses Promote and `⌫` presses Cancel, since each names its key with `shortcut`. The hint names both keys.
  Return opens the sheet, as on any card.
- `class=hidden hint:flex` shows "9m left" in the hint while the page shows. Builds prints the frame again every minute,
  so the words count down.
- A press of Promote sends the shown page's id, `b412`, and the button's `data.build`, so `approve` knows which build
  to promote.

[Boxes](../reference/blocks.md#boxes) lists the rest of the rules of a stack.

## Show it in the menu bar

Use the menu bar when people want the value in sight while they work. Add `"menubar"` to
[`places`](../reference/spot-toml.md#places):

```toml
places = ["card", "menubar"]
```

People can then turn on Show in the menu bar in your spot's Settings. The menu bar shows each block with
`menubar:flex`, like the ring above. [Prefixes](../reference/classes.md#prefixes) says how each block shows there.

## See also

- [Lay out a sheet](a-layout.md) places blocks on the card and the sheet.
- [Run every minute or on a schedule](../react/on-a-schedule.md) keeps the value fresh.
- [Answer as people type](../react/typing.md) shows your items in the panel's search.
- [Selected blocks](../reference/blocks.md#selected-blocks) says what a press of the card runs.
- [Prefixes](../reference/classes.md#prefixes) places a block in the hint.
