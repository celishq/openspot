# Keep your spot running

Most spots start fresh for each answer and forget everything between runs. A spot that stays starts once and keeps
running, so it can hold things in memory, or pay for a slow start only once.

CPU trend draws a chart of the CPU that grows while the panel is open, and keeps its points in a variable.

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

Openspot starts the script once and sends it each word, such as `show` or `openspot.system.load`. `openspot_serve` runs
`main` for each one, and `points` lives on between them, so every 5 seconds the chart gains a bar.

The same script works without `stay`, so you can run one word of it in Terminal with `openspot spot run cpu-trend show`.

## Know when it runs

A program that stays still costs your Mac while it waits, so it runs only while your spot shows. When Openspot closes its
stdin, end the program and each program it started. [When a stay runs](../reference/protocol.md#when-a-stay-runs) has the
rules.

To keep it running from when Openspot starts until it quits, add `"openspot.app.launch" = true` to `[on]`.

## Without the helper

A program that isn't a shell script reads each word as a block on stdin, and prints its answer between a `call=` and an
`end=` line. [Stay framing](../reference/protocol.md#stay-framing) has each line.

## See also

- [Build a compiled spot](swift.md) writes a spot in Swift or Rust.
- [Keep your own data](../remember/data.md) keeps what must outlive the program.
