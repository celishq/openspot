# Use the Mac: clipboard, screen, timers

You'll build Dates, a list of today's date in three forms. Press one, and it's on your clipboard.

## Make the spot

`dates.spot/spot.toml`:

```text
main = "dates.sh"
title = "Dates"
icon = "calendar"

[uses]
clipboard = "Copies the date you pick."
```

`dates.spot/dates.sh`:

```text
#!/bin/sh
case "$1" in
  show)
    for format in %F '%d %b %Y' %d/%m/%Y; do
      printf 'item=%s\ntitle=%s\n\n' "$(date "+$format")" "$(date "+$format")"
    done
    ;;
  press)
    date=$(sed -n 's/^input.openspot.item=//p')
    printf %s "$date" | openspot clipboard copy
    openspot notify "Copied $date"
    ;;
esac
```

Open Dates. It lists 2026-11-23, 23 Nov 2026 and 23/11/2026. Press one, and it's on your clipboard, and a notification says Copied 2026-11-23.

## How it works

Your spot asks the Mac for things with the `openspot` command. It's on the `PATH` of every run, and it works the same
in a terminal, so you can try each call by hand.

`[uses]` names what your spot needs from the Mac, each with why, in your spot's words. People see the list when they
add your spot, before it runs. Name each use your commands need. A command whose use is missing fails, and people see a message about it once a day.

`show` is a read: it prints what to show and changes nothing. Commands that change the Mac, such as `clipboard copy`,
work only in an act, such as `press`, and fail in a read.
[Words Openspot calls](../reference/spot-toml.md#words-openspot-calls) gives the mode of each word. `notify` works
anywhere.

## Tell the person

The `notify` command shows a notification, even when the panel is closed. A notification about a card the person can
see doesn't show. [A notification](../reference/commands.md#a-notification) has its options.

A notification can draw blocks, as your card does. The `notify` command reads a frame on stdin, the same lines that
`show` prints, and it may use your spot's own [views](../further/views.md). A class with the `notification:` prefix
applies only there:

```text
printf 'frame=\n\nnumber=backup\ntitle=Backup\nvalue=72\nmax=100\nvariant=ring\n' | openspot notify
```

## What you can ask

| Command                                     | Does                                                      | Use         |
| ------------------------------------------- | --------------------------------------------------------- | ----------- |
| `openspot clipboard copy`, `read`           | Copies stdin, the text of `--text` or a file, or reads text. | `clipboard` |
| `openspot clipboard paste`                  | Pastes into the front app.                                | `paste`     |
| `notify <words>`, `notify < frame`, `--remove <id>` | Shows a notification of words or of blocks, or takes it away. [A notification](../reference/commands.md#a-notification) has its options. | none        |
| `openspot window frame`, `move <frame>`     | Reads or moves the front window.                          | `windows`   |
| `openspot screen shot`, `record start`      | Takes a picture or a recording of the screen.             | `screen`    |
| `openspot color pick`, `folder pick`        | Asks people to pick a colour or a folder.                 | `color`, none |
| `openspot timer add <time> <action>`        | Runs an action of your spot at a time.                    | `timer`     |
| `openspot calendar`                         | Reads and adds events.                                    | `calendar`  |
| `openspot reminders`                        | Reads, adds and ticks reminders.                          | `reminders` |
| `openspot power lid-closed`                 | Keeps the Mac awake with its lid closed.                  | `power`     |

One use has no command: without `network`, your spot can't reach the network. Your spot writes only to its
[data folder](../remember/data.md), the temp folders and the folders that its
[`files`](../remember/settings.md#write-only-to-some-folders) key names. [The sandbox](../../TRUST.md#the-sandbox) says what else
it holds.

Some commands also need an access that macOS gives Openspot, such as Accessibility for `clipboard paste`. Your spot
can't run until people allow it in Settings › Access. [What macOS gives Openspot](../../TRUST.md#what-macos-gives-openspot)
lists the access of each command.

`openspot help <noun>` prints every verb of a noun, such as `openspot help screen`.

## Next

- [Use another spot](other-spots.md)
- [The openspot command](../reference/commands.md)
