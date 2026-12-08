# Keep your own data

Water counts the glasses you drink today, and starts over each day. The count lasts when you restart your Mac or
update Water.

Your spot keeps what must last in its data folder, which Openspot makes before the first run. Write anything your spot
makes there, such as a count or a list. A choice people make goes in a [setting](settings.md), and a copy you can fetch
again goes in a [cache](cache.md).

## Keep a value

Use the data folder for a value that must last through a restart and an update of your spot. Water keeps the count in
`$OPENSPOT_DATA/glasses`:

```toml
main = "water.sh"
title = "Water"
icon = "drop"
```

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
![Water's sheet, with Glasses today: 3 and Press to add one.](../images/water-today.png)

`OPENSPOT_DATA` is your spot's own folder, here `~/.config/openspot/data/water`. When you open Water, it shows
Glasses today: 0. When you press the item, `press` adds one glass, and it shows Glasses today: 1. `close=false` keeps the panel open after the press, and Openspot runs `show` again with the new count.

## Write a file whole

Water's `press` writes `glasses.new` first, not `glasses`. Openspot can stop a run at any moment, and a stop in the
middle of a write leaves half a file. To write safely, write a new file beside the old one, then move it into place, as
`press` does. A move is whole or not at all.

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

## See also

- [Settings people choose](settings.md) keeps a choice people make.
- [Keep a copy that goes old](cache.md) keeps data you fetch again.
- [Keep a timeline](timeline.md) keeps each thing with its time.
