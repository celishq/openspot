# Use the Mac: clipboard, screen, timers

Dates lists today's date in three forms, and copies the one you press.

Your spot asks the Mac for things with the `openspot` command, such as `clipboard copy`. The command is on the `PATH`
of every run. It works the same in Terminal, so you can try each call by hand. Each family of its commands needs a use,
which your spot names in `[uses]`.

## Change the Mac from an action

Use a command that changes the Mac, such as `clipboard copy`, when people press something. Dates names the use in its
`dates.spot/spot.toml`, with why it needs it:

```toml
main = "dates.sh"
title = "Dates"
icon = "calendar"

[uses]
clipboard = "Copies the date you pick."
```

People see that reason before your spot runs. `dates.sh` lists the dates in `show`, and copies one in `press`:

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

When you press 2026-11-23, it's on your clipboard, and a notification says Copied 2026-11-23.

`clipboard copy` works only in an act, such as `press`. In a read, such as `show`, it fails.
[The words](../reference/protocol.md#the-words) gives the mode of each word.

## Tell people

Dates tells you what it copied with a notification. `openspot notify` reaches people even when the panel is closed,
such as from a schedule, and it works in a read too. It takes words:

```sh
openspot notify "Copied the date"
```

It also takes a frame on stdin, with the same lines that `show` prints.
[A notification](../reference/commands-show.md#a-notification) has its flags and rules.

## Find the command you need

Dates needs only the clipboard, but your spot may need the screen, a timer or something else. Each use lets your spot
run one family of commands, such as `clipboard` or `timer`;
[The commands of each use](../reference/spot-toml.md#the-commands-of-each-use) lists them. To see the verbs of a family,
run `openspot help` with its name:

```sh
openspot help screen
```

[`[uses]`](../reference/spot-toml.md#uses) says what each use does.

## Ask for a permission of macOS

A use isn't always enough. Some commands also need a permission that macOS gives Openspot, such as Accessibility for
`clipboard paste`. People allow it in Settings.
[The permissions each call needs](../reference/spot-toml.md#the-permissions-each-call-needs) lists them all.

## Know what your spot can't reach

Uses also mark what your spot can't do. Without the use `network`, your spot can't reach the network. It writes only to
its [data folder](../remember/data.md), the temp folders and the folders of
[`files`](../remember/settings.md#write-only-to-some-folders). [The sandbox](../../TRUST.md#the-sandbox) says what else
it holds.

## See also

- [Talk to other spots](other-spots.md) calls the actions of another spot.
- [The openspot command](../reference/commands.md) lists every command.
