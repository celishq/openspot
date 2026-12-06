# Use the Mac: clipboard, screen, timers

You'll build Dates, a list of today's date in three forms. Press one, and it's on your clipboard.

## Make the spot

`dates.spot/spot.toml`:

```toml
main = "dates.sh"
title = "Dates"
icon = "calendar"

[uses]
clipboard = "Copies the date you pick."
```

`dates.spot/dates.sh`:

```sh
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

![Dates: three items, 2026-11-23, 23 Nov 2026 and 23/11/2026](../images/dates-list.png)

Open Dates. It lists 2026-11-23, 23 Nov 2026 and 23/11/2026. Press one to copy it, and a notification says
Copied 2026-11-23.

## How it works

Your spot asks the Mac for things with the `openspot` command. It's on the `PATH` of every run and works the same in
Terminal, so you can try each call by hand.

`[uses]` names what your spot needs, each with a reason in your spot's words. People see the list before your spot runs.

A command that changes the Mac, such as `clipboard copy`, works only in an act, such as `press`. It fails in a read,
such as `show`. [Words Openspot calls](../reference/spot-toml.md#words-openspot-calls) gives the mode of each word.

## Tell people

`openspot notify` shows a notification, even when the panel is closed, and it works in a read too. It takes words, or
a frame on stdin with the same lines that `show` prints. [A notification](../reference/commands.md#a-notification) has
its flags and rules.

## What you can ask

Each use lets your spot run a family of commands: `clipboard`, `paste`, `windows`, `screen`, `color`, `timer`,
`calendar`, `reminders` and `power`. [`[uses]`](../reference/spot-toml.md#uses) says what each one does, and
`openspot help <noun>` prints the verbs of one, such as `openspot help screen`. `notify` and `folder pick` need no use.

Without the use `network`, your spot can't reach the network. It writes only to its [data folder](../remember/data.md),
the temp folders and the folders of [`files`](../remember/settings.md#write-only-to-some-folders).
[The sandbox](../../TRUST.md#the-sandbox) says what else it holds.

Some commands also need a permission that macOS gives Openspot, such as Accessibility for `clipboard paste`. People allow it
in Settings. [What macOS gives Openspot](../../TRUST.md#what-macos-gives-openspot) lists the permissions of each
command.

## Next

- [Use another spot](other-spots.md)
- [The openspot command](../reference/commands.md)
