# Keep your spot running

To keep a value in memory between the words of your spot, or to pay for a slow start only once, keep your program
running and let it answer each later word. Such a program is your spot's server.

Most spots don't need it. Openspot starts your program for each word, and that's enough. A long job, such as an agent
or Caffeinate, doesn't need it either: it prints `end=0` and keeps working, as
[Work for minutes](../act/actions.md#work-for-minutes) shows.

The examples on this page come from CPU trend, a spot that draws a chart of the CPU over the last minutes. The chart
grows while the panel is open.

## Keep a value in memory

To keep a value, hold it in a variable and end your script with `openspot_calls`. CPU trend keeps its points in a
variable, and hears the event that brings each point:

```toml
main = "cpu-trend.sh"
title = "CPU trend"
icon = "cpu"

[on]
"openspot.system.load" = true
```

`cpu-trend.sh`:

```text
#!/bin/sh
. "$OPENSPOT_SH"
points=
main() {
  case "$1" in
    openspot.system.load) points="${points}value=$(value openspot.cpu)\n" ;;
    openspot.panel.away) exit 0 ;;
  esac
  printf 'frame=\nclass=gap-inner\n\nnumber=cpu\nvariant=series\ntitle=CPU\nmax=100\nunit=%%\nclass=h-32\n'
  printf "$points"
}
openspot_calls main "$@"
```

![CPU trend: a bar chart of the CPU over the last minutes, out of 100%](../images/cpu-trend.png)

`openspot_calls main "$@"` runs `main` for the first word, such as `show`. Then it runs `main` again in the same process
for each later word and each event, such as `openspot.system.load`. So `points` lives on, and every 5 seconds the chart
gains a bar.

When you close the panel, `openspot.panel.away` comes, and CPU trend exits. It costs your Mac nothing until you open the
panel again.

`main` answers one word at a time. When nobody wants the answer to a word anymore, such as a search that a newer one
replaced, `openspot_calls` stops each program that `main` started for it, and `main` goes on.

The word arrives as `$1`, and `value` gives its inputs. [The shell helper](../reference/protocol-macos.md#the-shell-helper)
lists each function.

## Try it in Terminal

To try your spot before it runs in the panel, run it in Terminal. Outside Openspot, `openspot_calls` answers the one
word and ends:

```sh
openspot spot run cpu-trend show
```

## Know when it runs

[What comes in](../reference/protocol.md#what-comes-in) says when `openspot.panel.away` comes, and
[When a server runs](../reference/protocol.md#when-a-server-runs) says when Openspot starts and stops your spot.

## Without the helper

To serve from Swift, use [the Swift helper](../reference/protocol-macos.md#the-swift-helper). To serve from any other
language, run the `calls` command of `openspot` and answer each block it prints, as
[Serve later calls](../reference/protocol.md#serve-later-calls) shows.

## See also

- [Build a compiled spot](swift.md) writes a spot in Swift or Rust.
- [The protocol](../reference/protocol.md) has every line a program takes and prints.
