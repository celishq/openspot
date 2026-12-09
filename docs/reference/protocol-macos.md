# The protocol on macOS

[The protocol](protocol.md) holds the rules that are the same on every system. This page says how Openspot keeps them on
macOS. It isn't frozen, and may change in any version.

## A process and its group

Openspot starts your program in a process group of its own. Each process that your program starts joins that group,
unless it makes a group of its own.

- A stop sends `SIGTERM` to the group, and `SIGKILL` 2 seconds later.
- After your program exits, Openspot leaves the rest of its group alone until Openspot quits.
- Openspot takes a link from a process in the group, or from one that such a process started.
- While your program runs, a process that dropped `OPENSPOT_LINK` is still known by its group, but it can't use
  `openspot run`, `openspot emit` or `openspot calls`.

## Stdin

A program that your script starts reads the script's stdin. To stop that, close it with `</dev/null`, as in
`curl "$url" </dev/null`.

## Variables

Your program gets these variables, as well as those of [The link](protocol.md#the-link):

| Variable          | Is                                                                 |
| ----------------- | ------------------------------------------------------------------ |
| `PATH`            | See below.                                                         |
| `LC_ALL`          | `en_US.UTF-8`.                                                     |

`PATH` holds, in order:

- the folder of the `openspot` command;
- the `PATH` Openspot started with;
- `/opt/homebrew/bin` and `/usr/local/bin`;
- `/usr/bin`, `/bin`, `/usr/sbin` and `/sbin`.

Your login shell's paths aren't on it.
