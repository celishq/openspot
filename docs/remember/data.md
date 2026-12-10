# Keep your own data

Your spot keeps what it makes, such as a count or a list, in a folder of its own. What's there lasts through a restart of
your Mac and an update of your spot. A choice people make belongs in a [setting](settings.md) instead, and a copy you
can fetch again in a [cache](cache.md).

The examples on this page come from Water, a spot that counts the glasses of water you drink today. Each section shows
only the lines it adds, and [the whole spot](#the-whole-spot) is at the end.

## Keep a value

Use the data folder for a value that must last through a restart and an update of your spot. Water keeps the count in
`$OPENSPOT_DATA/glasses`, as a line such as `2026-12-10=3`, and each run reads today's count from it:

```sh part
file="$OPENSPOT_DATA/glasses"
today=$(date +%F)
count=$(sed -n "s/^$today=//p" "$file" 2>/dev/null)
count=${count:-0}
```

`OPENSPOT_DATA` is your spot's own folder, here `~/.config/openspot/data/water`. `show` prints the count in one item:

```sh part
show) printf 'item=drink\ntitle=Glasses today: %s\ndetail=Press to add one\nclose=false\n' "$count" ;;
```

![Water's sheet, with Glasses today: 3 and Press to add one.](../images/water-today.png)

When you open Water, it shows Glasses today: 0. When you press the item, `press` adds one glass, and it shows Glasses
today: 1. `close=false` keeps the panel open after the press, and Openspot runs `show` again with the new count.

## Write a file whole

Openspot can stop a run at any moment, and a stop in the middle of a write leaves half a file. That's why Water's
`press` writes `glasses.new` first, then moves it over `glasses`:

```sh part
press)
  printf '%s=%s\n' "$today" "$((count + 1))" > "$file.new"
  mv "$file.new" "$file"
  ;;
```

A move is whole or not at all, so the count is always either the old one or the new one.

The [shell helper](../reference/protocol.md#the-shell-helper) does the same in one line:

```sh norun
. "$OPENSPOT_SH"
openspot_keep "$OPENSPOT_DATA/glasses" "$(date +%F)=1"
```

## Know what lasts

The data folder sits outside your spot's folder, so updating or removing the spot leaves the data alone. Never
keep data in the spot's own folder.

Outside its data folder, your spot writes only where [The sandbox](../../TRUST.md#the-sandbox) lets it, such as the
folders that [Write only to some folders](settings.md#write-only-to-some-folders) names. People see those folders
when they add your spot.

## The whole spot

<details>
<summary>Water</summary>

`water.spot/spot.toml`:

```toml
main = "water.sh"
title = "Water"
icon = "drop"
```

`water.spot/water.sh`:

```sh
#!/bin/sh
file="$OPENSPOT_DATA/glasses"
today=$(date +%F)
count=$(sed -n "s/^$today=//p" "$file" 2>/dev/null)
count=${count:-0}
case "$1" in
  show) printf 'item=drink\ntitle=Glasses today: %s\ndetail=Press to add one\nclose=false\n' "$count" ;;
  press)
    printf '%s=%s\n' "$today" "$((count + 1))" > "$file.new"
    mv "$file.new" "$file"
    ;;
esac
```

</details>

## See also

- [Settings people choose](settings.md) keeps a choice people make.
- [Keep a copy that goes old](cache.md) keeps data you fetch again.
- [Keep a timeline](timeline.md) keeps each thing with its time.
