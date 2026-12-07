# Keep your spot running

A spot with `stay = true` starts once and stays running, so it keeps what it holds in memory from one word to the next.

Most spots start fresh for each word, which suits most work. Use `stay` when your spot remembers something between
words, or when it's slow to start, so it pays that cost once. The shell helper runs a staying script for you. A program in another language reads
each word from stdin itself.

## Keep a value in memory

Use this when your spot builds something up over time, such as a chart of the last minutes. CPU trend keeps its points
in a variable, so the chart grows while the panel is open. Set `stay` in `spot.toml`, and hear the event that brings
each point:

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

The same script still works without `stay`, so you can run one word of it:

```text
openspot spot run cpu-trend show
```

## Know when it runs

Your script runs while your spot shows: while the panel is open with its card, or while it's in the menu bar. When
nothing shows it, Openspot closes its stdin. Your script should then end, along with each program it started.

When people click outside the panel and soon open it again, the sheet shows your last answer at once. Meanwhile,
Openspot starts your script again and asks it.

To keep it running from when Openspot starts until it quits, add `"openspot.app.launch" = true` to `[on]`.

## Without the helper

Use this when your program isn't a shell script. It reads each word as one block on stdin:

```ini
call=7
arg=openspot.system.load
input.openspot.cpu=12
input.openspot.memory=40
```

Your program prints `call=7` and `---`, then its answer, then `---`, `end=7` and `---`. A block `stop=7` asks it to
stop that call. [Stay framing](../reference/protocol.md#stay-framing) has each line.

A frame printed outside a call, such as a new list after `end=7`, shows at once while the panel stays open. After a
press that closes the panel, such a frame waits until the panel has closed, so the panel closes on the list it had. A
list printed inside that press's call is its answer, and keeps the panel open on it.

## See also

- [Build a compiled spot](swift.md) writes a spot in Swift or Rust.
- [The protocol](../reference/protocol.md) has every line a program reads and prints.
