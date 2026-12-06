# Keep a timeline

You'll build Moods, which keeps how you feel through the day. Press an item to add a mood. Openspot keeps it with its
time in the timeline, and the sheet lists the last five.

## Make the spot

`moods.spot/spot.toml`:

```toml
main = "moods.sh"
title = "Moods"
icon = "face.smiling"

[uses]
timeline = "Keeps each mood with its time."
```

`moods.spot/moods.sh`:

```sh
#!/bin/sh
case "$1" in
  show)
    printf 'item=good\ntitle=Good\nclose=false\n\nitem=tired\ntitle=Tired\nclose=false\n\n'
    openspot timeline list --limit 5 | sed 's/^item=/item=past-/'
    ;;
  press)
    mood=$(sed -n 's/^input.openspot.item=//p')
    case "$mood" in past-*) exit 0 ;; esac
    openspot timeline add text="$mood" key="$(date +%F)-$mood" >/dev/null
    ;;
esac
```
![Moods' sheet, with Good and Tired, and two moods kept in the timeline under them.](../images/moods.png)

Open Moods and press Good. An item, good, shows under the two moods. Press Good again, and that item moves to the top
instead of showing twice.

## How it works

`openspot timeline add` keeps one entry and prints its id. It takes one value, `text=`, `url=`, or `file=` once for
each file, as words or as lines on stdin, and adds nothing without one.

`title=`, `detail=`, `app=` (the bundle ID of the app it came from) and `icon=` say how the entry shows. `key=` names
the entry, so an add with the same key moves that entry to the top with the new value. `tag=` adds a tag, once for each
tag. `at=` sets a past time in ISO 8601; without it, the entry takes the time of the add.

A [peek](../show/peek.md) on stdin after the value is kept with the entry, with a copy of each picture and without each
button that has no `action=`. By default, a peek over 8 KB fails, and the entry is kept without it.

`openspot timeline list` prints your spot's entries, newest first, each an item with its `kind` and its kept peek. [The guide of timeline](../../app/Help/timeline.md) has its flags and search words.

## What lasts

An entry lasts 30 days by default, and keeps a copy of a file of up to 25 MB; see
[Keep and pause](../../app/Help/timeline.md#keep-and-pause). `openspot timeline forget <id>` takes an entry out, and
`openspot timeline restore <id>` brings it back within 10 minutes.

## Beyond your own spot

A spot with the use `timeline` gets every event of its `[on]`, even while the panel is closed. The Clipboard spot keeps
each copy this way:

```text
openspot.clipboard.change) openspot clipboard read --blocks | openspot timeline add >/dev/null ;;
```

A spot reads only its own timeline. `--spot <id>` reads another spot's, and `--all` reads every timeline. Both need
`context` in `[uses]`. While a spot that read a timeline has its sheet open, another spot's add to that timeline runs
its `show` again.

## Next

- [Keep your own data](data.md)
- [Answer when the Mac changes](../react/mac-events.md)
