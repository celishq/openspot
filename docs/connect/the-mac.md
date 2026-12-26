# Use the Mac: clipboard, screen, timers

Your spot reaches the Mac, such as the clipboard, the screen or a timer, through the `openspot` command. You can try
each call by hand in Terminal.

Dates lists today's date in three forms, and copies the one you press.

`dates.spot/spot.toml`:

```toml
main = "dates.sh"
title = "Dates"
icon = "calendar"
```

`dates.spot/dates.sh`:

```sh
#!/bin/sh
. "$OPENSPOT_SH"
case "$1" in
  show)
    for format in %F '%d %b %Y' %d/%m/%Y; do
      printf 'item=%s\ntitle=%s\n\n' "$(date "+$format")" "$(date "+$format")"
    done
    ;;
  press)
    date=$(value openspot.item)
    printf %s "$date" | openspot clipboard copy
    openspot notify "Copied $date"
    ;;
esac
```

![Dates: three items, 2026-11-23, 23 Nov 2026 and 23/11/2026](../images/dates-list.png)

`[uses]` names each family of commands your spot calls, with why it needs it. People see that reason before your spot runs.

A command that changes the Mac, such as `clipboard copy`, works only in an act, such as `press`. In a
[read](../reference/protocol.md#the-words), such as `show`, it fails.

## Find the command you need

[The table of uses](../reference/spot-toml.md#uses) lists each family, and the permission that macOS asks people for. To see
the verbs of one, run `openspot help` with its name:

```sh
openspot help screen
```

For example, `openspot screen shot` takes a [screenshot](../reference/screen-capture.md), and `openspot front app` prints
the app in front. When only one action needs a use, such as `paste`, give it to [that action](../reference/spot-toml.md#actionsid), so
the rest of your spot works without it.

## Tell people

`openspot notify` reaches people even when the panel is closed, such as from a schedule, and it works in a read too:

```sh
openspot notify "Copied the date"
```

[A notification](../reference/commands-show.md#a-notification) has its flags, such as an action that a click runs.

## Reach only some folders

Your spot reads and writes its own folder, its [data folder](../remember/data.md), the temp folders and what people give it.
When it must reach others, such as caches it cleans, name them in `files`:

```toml
title = "Junk"
files = ["~/Library/Caches/Homebrew", "~/.npm/_cacache"]
```

People see these folders when they add your spot, and only they change the list, in its Settings. Your spot gets each one
as a [`setting.files=`](../reference/spot-toml.md#files) line. [The sandbox](../reference/sandbox.md) says what else your spot
can reach.

When people should choose the folders, ask with a setting. `writes = false` lets your spot read them and change nothing:

```toml
[settings]
folders = { type = "[file]", takes = ["folder"], writes = false }
```

## See also

- [Fetch from the web](the-web.md) names the sites your spot reaches.
- [The openspot command](../reference/commands.md) lists every command.
