# Use the Mac: clipboard, screen, timers

Your spot asks the Mac for things with the `openspot` command.

The command is on the `PATH` of every run. It works the same in Terminal, so you can try each call by hand. Each family
of its commands needs a use, which your spot names in `[uses]`.

## Change the Mac from an action

Use a command that changes the Mac, such as `clipboard copy`, when people press something. Dates lists today's date in
three forms and copies the one people press. Its `dates.spot/spot.toml` names the use and why it needs it:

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
[Words Openspot calls](../reference/spot-toml.md#words-openspot-calls) gives the mode of each word.

## Tell people

Use `openspot notify` to reach people even when the panel is closed, such as from a schedule. It works in a read too.
It takes words:

```sh
openspot notify "Copied the date"
```

It also takes a frame on stdin, with the same lines that `show` prints.
[A notification](../reference/commands.md#a-notification) has its flags and rules.

## Find the command you need

Each use lets your spot run one family of commands: `clipboard`, `paste`, `windows`, `screen`, `color`, `timer`,
`calendar`, `reminders` and `power`. `notify` and `folder pick` need no use. To see the verbs of a family, run
`openspot help` with its name:

```sh
openspot help screen
```

[`[uses]`](../reference/spot-toml.md#uses) says what each use does.

## Ask for a permission of macOS

Some commands also need a permission that macOS gives Openspot, such as Accessibility for `clipboard paste`. People
allow it in Settings. [What macOS gives Openspot](../../TRUST.md#what-macos-gives-openspot) lists the permissions of
each command.

## Know what your spot can't reach

Without the use `network`, your spot can't reach the network. It writes only to its [data folder](../remember/data.md),
the temp folders and the folders of [`files`](../remember/settings.md#write-only-to-some-folders).
[The sandbox](../../TRUST.md#the-sandbox) says what else it holds.

## See also

- [Talk to other spots](other-spots.md) calls the actions of another spot.
- [The openspot command](../reference/commands.md) lists every command.
