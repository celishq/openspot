# Your first spot

You'll build Ports: a list of the programs that listen on a port, such as a server you forgot on :3000. Press a row,
and that program stops.

<!-- draw: lsof() { printf 'COMMAND PID USER FD TYPE DEVICE SIZE NODE NAME\nnode 4120 me 21u IPv4 0x1 0t0 TCP *:3000 (LISTEN)\npostgres 812 me 7u IPv4 0x2 0t0 TCP 127.0.0.1:5432 (LISTEN)\npython3 5051 me 3u IPv6 0x3 0t0 TCP *:8080 (LISTEN)\n'; }; . "$EXAMPLE" -->
![Ports in the Openspot panel: a row for each port, such as :3000 with node under it](images/first-spot.png)

## Make the folder

A spot is a folder with two files. Make the folder in `~/.config/openspot/spots`:

```text
~/.config/openspot/spots/
  ports.spot/
    spot.toml
    ports.sh
```

`spot.toml` names the script that runs and gives your spot its name and icon:

```toml
main = "ports.sh"
title = "Ports"
icon = "network"
```

The icon is the name of any [SF Symbol](https://developer.apple.com/sf-symbols/), or an emoji.

## Write the script

`ports.sh` does the work:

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

```text
chmod +x ~/.config/openspot/spots/ports.spot/ports.sh
```

Press `⌃Space`. Ports is in the panel. Press it to see the list.

## How it works

Openspot asks, and your spot answers. When you open Ports, Openspot runs `ports.sh show`, and the script prints one
block for each port:

```ini
item=4120
title=:3000
detail=node

item=812
title=:5432
detail=postgres
```

A block is a few `key=value` lines, and a blank line ends it. `item=` starts a row and gives it an id. `title` and
`detail` are the two lines you see. `show` is a read: it prints what to show and changes nothing.

When you press a row, Openspot runs `ports.sh press` and sends the row's id on stdin:

```ini
input.openspot.item=4120
```

An input that Openspot adds starts with `input.openspot.`, and an input that your spot declares comes as
`input.<name>`. `press` is an act: it may change the Mac, and the Timeline keeps it. Every other page adds one more
[word Openspot calls](reference/spot-toml.md#words-openspot-calls), or one more thing your spot can print.

## Try it from the terminal

Run the spot the way Openspot does, with no panel:

```text
openspot spot run ports show
```

It prints what your script printed. To see a failure, add `echo 'no lsof' >&2; exit 1` as the script's first line. The
card shows a warning sign. Click it, or press `⌘Y` on the card, and the Timeline shows the failed run with its stderr
and its exit code. `⌘K` on it copies a prompt that asks a coding agent to fix it.
[Build and check a spot](build-and-check-a-spot.md) shows the other commands.

A spot can also be one JavaScript file, which runs inside the app; see [Write it in JavaScript](further/javascript.md).

## Next

[How Openspot works](../SPOTS.md) shows the whole model. Then pick what you want your spot to do from its map.
