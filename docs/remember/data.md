# Keep your own data

You'll build Water, which counts the glasses you drink today. Press the row to add one. The count lasts through a
restart and an update of the spot, and starts again each day.

## Make the spot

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

Open Water. It shows Glasses today: 0. Press the row, and it shows Glasses today: 1.

## How it works

`OPENSPOT_DATA` is your spot's own folder, `~/.config/openspot/data/water`. Openspot makes it before the first run.
Keep anything that lasts there. `close=false` keeps the panel open after the press, and Openspot runs `show` again.

Openspot can stop a run at any moment, and a stop in the middle of a write leaves half a file. So write a new file
beside the old one, then move it into place, as `press` does. A move is whole or not at all. `openspot_keep` of the
[shell helper](../reference/protocol.md#the-shell-helper) does the same in one line:

```text
. "$OPENSPOT_SH"
openspot_keep "$OPENSPOT_DATA/glasses" "$(date +%F)=1"
```

## What lasts

The data folder sits outside your spot's folder. An update of the spot changes its folder and leaves the data alone.
Removing the spot keeps the data too. So never keep data in the spot's own folder.

Your spot writes only to its data folder, the temp folders and the folders that
[Write only to some folders](settings.md#write-only-to-some-folders) names. People see those folders when they add it.

## Next

- [Settings people choose](settings.md), for a choice people make
- [Keep a copy that goes old](cache.md), for data you fetch again
