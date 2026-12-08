# Keep your spot running

CPU trend draws a chart of the CPU over the last minutes. It keeps its points in memory, so the chart grows while the
panel is open and is still there when you open it again.

Most spots start fresh for each word. A spot with `stay = true` starts once and stays running, so
it keeps what it holds in memory from one word to the next. Use `stay` when your spot remembers something between words,
or when it's slow to start, so it pays that cost once. The shell helper runs a staying script for you. A program in
another language reads each word from stdin itself.

## Keep a value in memory

Use this when your spot builds something up over time, such as a chart of the last minutes. CPU trend keeps its points
in a variable. Set `stay` in `spot.toml`, and hear the event that brings each point:

```toml
main = "cpu-trend.sh"
title = "CPU trend"
icon = "cpu"
stay = true

[on]
"openspot.system.load" = true
```

`cpu-trend.sh`:

```sh
#!/bin/sh
. "$OPENSPOT_SH"
points=
main() {
  if [ "$1" = openspot.system.load ]; then
    points="${points}value=$(value openspot.cpu)\n"
  fi
  printf 'frame=\nclass=gap-inner\n\nnumber=cpu\nvariant=series\ntitle=CPU\nmax=100\nunit=%%\nclass=h-32\n'
  printf "$points"
}
openspot_serve main "$@"
```

![CPU trend: a bar chart of the CPU over the last minutes, out of 100%](../images/cpu-trend.png)

Openspot starts the script once and sends it each word, such as `show` or `openspot.system.load`. So `points` lives on
between them, and every 5 seconds the chart gains a bar. When you open the panel again, the chart is still there.

`openspot_serve main "$@"` runs `main` once for each word. The word arrives as `$1`, and `value` reads its inputs.
[The shell helper](../reference/protocol.md#the-shell-helper) lists each function.

## Try it in Terminal

You can try CPU trend before it ever runs in the panel. The same script still works without `stay`, so you can run one
word of it:

```sh
openspot spot run cpu-trend show
```

## Know when it runs

A script that stays running still costs your Mac while it waits. Your script runs only while your spot shows. When
Openspot closes its stdin, end the script and each program it started.
[When a stay runs](../reference/protocol.md#when-a-stay-runs) says when Openspot starts and ends it.

To keep it running from when Openspot starts until it quits, add `"openspot.app.launch" = true` to `[on]`.

## Without the helper

The shell helper hides how each word reaches CPU trend. Use this when your program isn't a shell script. It reads each
word as one block on stdin:

```ini
call=7
arg=openspot.system.load
input.openspot.cpu=12
input.openspot.memory=40
```

Your program prints `call=7` and `---`, then its answer, then `---`, `end=7` and `---`.
[Stay framing](../reference/protocol.md#stay-framing) has each line.

## See also

- [Build a compiled spot](swift.md) writes a spot in Swift or Rust.
- [The protocol](../reference/protocol.md) has every line a program reads and prints.
