# Your first spot

A spot is a small program that Openspot shows on its panel. Your first one is Ports, which lists the programs that listen
on a port, like a server you forgot on :3000, and stops the one you press.

![Ports in the Openspot panel: an item for each port, such as :3000 with node under it](images/first-spot.png)

## Make the folder

A spot is a folder in `~/.config/openspot/spots`. Ports needs two files:

```text
~/.config/openspot/spots/
  ports.spot/
    spot.toml
    ports.sh
```

`spot.toml` names the script to run, and gives your spot its title and icon:

```toml
main = "ports.sh"
title = "Ports"
icon = "network"
```

The icon is any [SF Symbol](https://developer.apple.com/sf-symbols/) name, or an emoji.

## Write the script

`ports.sh` answers two questions: what to show, and what to do when you press an item:

```sh
#!/bin/sh
case "$1" in
  show)
    lsof -nP -iTCP -sTCP:LISTEN | tail -n +2 | sort -u -k2,2 |
      while read -r name pid _ _ _ _ _ _ address _; do
        printf 'item=%s\ntitle=:%s\ndetail=%s\n\n' "$pid" "${address##*:}" "$name"
      done
    ;;
  press)
    pid=$(sed -n 's/^input.openspot.item=//p')
    kill "$pid"
    ;;
esac
```

Make it executable:

```sh norun
chmod +x ~/.config/openspot/spots/ports.spot/ports.sh
```

To see the list, press `⌃Space`, then press Ports in the panel.

## How it works

When you open Ports, Openspot runs `ports.sh show`. The script prints one block for each port:

```ini
item=4120
title=:3000
detail=node

item=812
title=:5432
detail=postgres
```

A block is a few `key=value` lines, and a blank line ends it. `item` gives the block its id, and `title` and `detail`
are the two lines you see.

When you press an item, Openspot runs `ports.sh press` and sends the item's id on stdin:

```ini
input.openspot.item=4120
```

`show` and `press` are two of the [words Openspot calls](reference/protocol.md#the-words).

## See also

- [Build and check a spot](build-and-check-a-spot.md) runs your spot from the terminal, and says how to read a run that
  fails.
- [How Openspot works](../SPOTS.md) maps what your spot can do next.
