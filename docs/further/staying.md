# Keep your spot running

Most spots start fresh for each answer and forget everything between runs. A spot that serves answers its first word,
then keeps running and answers each later word in the same process. So it can hold things in memory, or pay for a slow
start only once.

The examples on this page come from CPU trend, a spot that draws a chart of the CPU over the last minutes. The chart
grows while the panel is open.

## Keep a value in memory

Use this when your spot builds something up over time, such as a chart of the last minutes. CPU trend keeps its points
in a variable, and hears the event that brings each point:

```toml
main = "cpu-trend.sh"
title = "CPU trend"
icon = "cpu"

[on]
"openspot.system.load" = true
```

`cpu-trend.sh`:

```sh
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

`openspot_calls main "$@"` runs `main` for the first word, such as `show`, and ends that call. Then it asks Openspot
for each later word, such as `openspot.system.load`, and runs `main` for it in the same process. So `points` lives on
between them, and every 5 seconds the chart gains a bar. When you close the panel, `openspot.panel.away` comes, and
CPU trend exits, so it costs your Mac nothing until you open the panel again.

The word arrives as `$1`, and `value` reads its inputs. [The shell helper](../reference/protocol.md#the-shell-helper)
lists each function.

## Try it in Terminal

You can try CPU trend before it ever runs in the panel. Outside a run of Openspot, `openspot_calls` answers the one
word and ends:

```sh
openspot spot run cpu-trend show
```

## Know when it runs

A program that keeps running still costs your Mac while it waits. Openspot sends it `openspot.panel.away` when nothing
shows your spot anymore. Exit then, unless your spot has work to finish. To keep it running from when Openspot starts
until it quits, add `"openspot.app.launch" = true` to `[on]`.

Openspot stops the process when you stop it in the card's ⌘K menu, when its file changes and when Openspot quits. The
next word then starts it again. A spot that fails 3 times in one minute after its first word starts no more until its
file changes. [Serve later calls](../reference/protocol.md#serve-later-calls) has each rule.

## Without the helper

The shell helper hides how each word reaches CPU trend. A Swift program has a helper of its own; see
[Serve later calls in Swift](swift.md#serve-later-calls-in-swift). Use this when your program has no helper. Answer the
first word as any run does. Then run `openspot calls`, and once it prints its first line, a blank line, print `end=` and
`---`. `openspot calls` then prints each later call as one block:

```ini
call=7
arg=openspot.system.load
input.openspot.cpu=12
input.openspot.memory=40
```

Your program prints `call=7` and `---` on its own stdout, then its answer, then `---`, `end=7` and `---`.
[Serve later calls](../reference/protocol.md#serve-later-calls) has each line.

## See also

- [Build a compiled spot](swift.md) writes a spot in Swift or Rust.
- [The protocol](../reference/protocol.md) has every line a program reads and prints.
