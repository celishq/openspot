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

Openspot sends `openspot.panel.away` when nothing shows your spot anymore. Exit then, unless your spot has work to
finish. [When a server runs](../reference/protocol.md#when-a-server-runs) says when Openspot starts and stops it.

## Without the helper

A Swift program has [a helper of its own](swift.md#serve-later-calls-in-swift). A program with no helper runs
`openspot calls` and answers each block it prints, as [Serve later calls](../reference/protocol.md#serve-later-calls)
shows.

## See also

- [Build a compiled spot](swift.md) writes a spot in Swift or Rust.
- [The protocol](../reference/protocol.md) has every line a program reads and prints.
