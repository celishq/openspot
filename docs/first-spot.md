# Your first spot

A spot is a small program that Openspot shows on its panel. Your first one is Ports. It lists the programs that listen
on a port, like a server you forgot on :3000, and stops the one you press.

Ports is two small files: a few lines of settings and a short shell script. It's small on purpose. It shows the one idea
every spot is built on: Openspot asks, and your spot answers with a few lines of text.

![Ports in the Openspot panel: an item for each port, such as :3000 with node under it](images/first-spot.png)

## Make the folder

A spot is a folder in `~/.config/openspot/spots`. Ports needs a folder with two files:

```text
~/.config/openspot/spots/
  ports.spot/
    spot.toml
    ports.sh
```

The first file, `spot.toml`, names the script to run. It also gives your spot its title and icon:

```toml
main = "ports.sh"
title = "Ports"
icon = "network"
```

The icon is any [SF Symbol](https://developer.apple.com/sf-symbols/) name, or an emoji.

## Write the script

The second file, `ports.sh`, does the work. It answers two questions: what to show, and what to do when you press
an item:

```sh
#!/bin/sh
case "$1" in
  show)
    lsof -nP -iTCP -sTCP:LISTEN | tail -n +2 | sort -u -k2,2 | sed 's/\\/\\\\/g' |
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

To see the list, press `⌃Space`, then press Ports in the panel. That's a whole spot.

## How it works

When you open Ports, Openspot runs `ports.sh show`. The script prints one block
for each port:

```ini
item=4120
title=:3000
detail=node

item=812
title=:5432
detail=postgres
```

Each block is a few `key=value` lines, and a blank line ends it. `item` gives the block its id, and `title` and
`detail` are the two lines you see. A backslash in a value starts an escape, such as `\n` for a new line, so the
script doubles each backslash that `lsof` prints.

When you press an item, Openspot runs `ports.sh press` and sends the item's id on stdin:

```ini
input.openspot.item=4120
```

`show` and `press` are two of the [words Openspot calls](reference/protocol.md#the-words). Each other page of the
guide adds one more word, or one more thing your spot can print.

## Try it from the terminal

You don't need the panel to try a change. To run your spot the way Openspot does, with no panel, run:

```sh
openspot spot run ports show
```

It prints what your script printed, so you see each line before the panel draws it.

## See a failure

Sooner or later a script fails. When it does, its card shows a warning sign. To see one, add
`echo 'no lsof' >&2; exit 1` right after `#!/bin/sh`.

To see the failed run, click the sign, or press `⌘Y` on the card. The Timeline shows the run with its stderr and exit
code. To have a coding agent fix it, press `⌘K` on the run to copy a prompt for the agent.

## Next

Ports shows a list and acts on a press. From here:

- [Build and check a spot](build-and-check-a-spot.md) shows each command that tries a spot.
- [How Openspot works](../SPOTS.md) maps what your spot can do next.
- [Write it in JavaScript](further/javascript.md) makes a spot of one file that runs inside the app.
