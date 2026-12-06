# Keep your spot running

You'll build CPU trend: a chart of the CPU over the last minutes. It keeps its points in memory, so the chart grows
while the panel is open and is still there when you open it again.

## Make the folder

`cpu-trend.spot/spot.toml`:

```toml
main = "cpu-trend.sh"
title = "CPU trend"
icon = "cpu"
stay = true

[on]
"openspot.system.load" = true
```

`cpu-trend.spot/cpu-trend.sh`:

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

Every 5 seconds the chart gains a bar.

## How it works

Most spots start fresh for each word. With `stay = true`, Openspot starts your script once and sends it each word, such
as `show` or `openspot.system.load`. So `points` lives on between them. A spot that's slow to start pays that cost once,
and a spot that remembers something keeps it in memory.

`openspot_serve main "$@"` runs `main` once for each word, with the word as `$1` and the inputs ready for `value`. The
same script still works without `stay`, so you can try it in Terminal:

```text
openspot spot run cpu-trend show
```

## When it runs

Your script runs while your spot shows: while the panel is open with its card, or while it's in the menu bar. When
nothing shows it, Openspot closes its stdin. Your script should then end, along with each program it started.

When people click outside the panel and soon open it again, the sheet shows your last answer at once while Openspot
starts your script again and asks it. With `"openspot.app.launch" = true` in `[on]`, it runs from when Openspot starts
until it quits.

## Without the helper

A program in another language reads each word as one block on stdin:

```ini
call=7
arg=openspot.system.load
input.openspot.cpu=12
input.openspot.memory=40
```

It prints `call=7` and `---`, then its answer, then `---`, `end=7` and `---`. A block `stop=7` asks it to stop that
call. [Stay framing](../reference/protocol.md#stay-framing) has each line.

A frame it prints outside a call, such as a new list after `end=7`, shows at once while the panel stays open. After a
press that closes the panel, it shows only once the panel has closed, so the panel closes on the list it had. A list
printed inside that press's call is its answer, and keeps the panel open on it.

## Next

- [Build a compiled spot](swift.md)
- [The protocol](../reference/protocol.md)
