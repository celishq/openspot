# Keep your own data

Your spot keeps what it makes, such as a count or a list, in a folder of its own. What's there lasts through a restart of
your Mac and an update of your spot, and stays when people remove the spot.

Water counts the glasses of water you drink today.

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

![Water's sheet, with Glasses today: 3 and Press to add one.](../images/water-today.png)

`OPENSPOT_DATA` is your spot's data folder, here `~/.config/openspot/data/water`. Never keep data in the spot's own folder,
since an update replaces it.

## Write a file whole

Openspot can stop a run at any moment, and a stop in the middle of a write leaves half a file. That's why `press` writes
`glasses.new` first, then moves it over `glasses`. The [shell helper](../reference/protocol.md#the-shell-helper) does the
same in one line:

```sh norun
. "$OPENSPOT_SH"
openspot_keep "$OPENSPOT_DATA/glasses" "$(date +%F)=1"
```

## See also

- [Settings people choose](settings.md) keeps a choice people make.
- [Keep a copy that goes old](cache.md) keeps data you can fetch again.
- [Reach only some folders](../connect/the-mac.md#reach-only-some-folders) lets your spot write outside its folder.
