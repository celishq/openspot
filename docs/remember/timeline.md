# Keep a timeline

You'll build Moods, which keeps how you feel through the day. Press a row to add a mood. Openspot keeps each one with
its time in the timeline, and the sheet lists the last five.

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

Open Moods and press Good. A row, Good, shows under the two moods. Press Good again, and the row moves to the top
instead of showing twice.

## How it works

`openspot timeline add` keeps one entry and prints its id. It takes one value: `text=`, `url=`, or `file=` once for
each file. With no words, it reads the same lines on stdin, and adds nothing when they hold no value. Other keys:

- `title=`, `detail=`, `app=`, the bundle ID of the app it came from, and `icon=` say how the entry shows.
- `key=` names the entry. An add with the key of an entry the spot kept moves that entry to the top with the new value.
- `tag=` adds a tag, once for each tag, such as `tag=work`.
- `at=` sets the time of an entry of the past, as ISO 8601, such as `2026-11-20T08:00:00+01:00`. Without it, the entry
  takes the time of the add.

A [peek](../show/peek.md) on stdin after the value is kept with the entry, so `⌘P` shows it in the Timeline after your
spot is gone. Openspot keeps a copy of each picture in it and drops each button with no `action=`. By default, a peek
of more than 8 KB fails, and the entry is kept without it.

`openspot timeline list` prints your spot's entries, newest first. Each is an item with its `kind`, its `text`, `url`
or `file`, and its other keys, and its kept peek follows it. Its flags and search words, such as `--within 1d` or
`tag:work`, are in [the guide of timeline](../../app/Help/timeline.md).

## What lasts

Openspot keeps each entry for 30 days by default, and a file of up to 25 MB as a copy, so the entry keeps it after
people delete the file. [The guide of timeline](../../app/Help/timeline.md#keep-and-pause) has the rest.
`openspot timeline forget <id>` takes an entry out, and `openspot timeline restore <id>` brings it back within 10
minutes.

## Beyond your own spot

A spot with `timeline` in its `[uses]` gets every event of its `[on]`, also while the panel is closed. The Clipboard
spot keeps each copy so:

```text
openspot.clipboard.change) openspot clipboard read --blocks | openspot timeline add >/dev/null ;;
```

A spot reads only its own timeline. `--spot clipboard` reads the timeline of the spot `clipboard`, and `--all` every
timeline. Both need `context` in `[uses]`, since a timeline holds what people did. While a spot that read a timeline
has its sheet open, an add to that timeline by another spot runs its `show` again.

## Next

- [Keep your own data](data.md)
- [Answer when the Mac changes](../react/mac-events.md)
