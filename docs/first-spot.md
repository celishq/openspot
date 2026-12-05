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

Openspot asks, your spot answers.

When you open Ports, Openspot runs `ports.sh show`. The script prints one block for each port:

```ini
item=4120
title=:3000
detail=node

item=812
title=:5432
detail=postgres
```

Each block is a few `key=value` lines, and a blank line ends it. `item=` starts a row and gives it an id. `title` and
`detail` are the two lines you see.

`show` is a read: it prints what to show and changes nothing.

When you press a row, Openspot runs `ports.sh press` and sends the row's id on stdin:

```ini
input.openspot.item=4120
```

A line that Openspot adds starts with `input.openspot.`. An input that your spot declares comes as `input.<name>`.

`press` is an act: it may change the Mac, and the Timeline keeps it. That's the whole idea. Every other page adds one
more [word Openspot calls](reference/spot-toml.md#words-openspot-calls), or one more thing your spot can print.

## Try it from the terminal

You don't need the panel to test a spot. Run it the way Openspot does:

```text
openspot spot run ports show
```

It prints what your script printed. By default, `show` has 10 seconds to print its first block, and `press` has 60
seconds.

To see what a failure looks like, break the script on purpose: add `echo 'no lsof' >&2; exit 1` as its first line.
The card shows a warning sign. Click it, or press `⌘Y` on the card, and the Timeline shows the failed run with its
stderr and its exit code. `⌘K` on it copies a prompt that asks a coding agent to fix it.
[Build and check a spot](build-and-check-a-spot.md) shows more ways to find what's wrong.

## The same idea in JavaScript

A spot can also be one JavaScript file. Openspot runs it inside the app, so it answers instantly, but it can't start
other programs. That's why Ports is a script. Here's a spot that shows the time in three cities:

`clocks.spot/spot.toml`:

```toml
main = "clocks.js"
title = "Clocks"
icon = "globe"
```

`clocks.spot/clocks.js`:

```js
export default {
  async show() {
    return ["Europe/Paris", "America/New_York", "Asia/Tokyo"].map((zone) => ({
      item: zone,
      title: new Date().toLocaleTimeString("en-GB", { timeZone: zone, hour: "2-digit", minute: "2-digit" }),
      detail: zone.split("/")[1].replace("_", " "),
    }))
  },
}
```

Instead of printing lines, `show` returns one object for each row. The keys are the same: `item`, `title`, `detail`.

## Next

[How Openspot works](../SPOTS.md) shows the whole model: the actions and events that spots trade. Then pick what
you want your spot to do from its map.
