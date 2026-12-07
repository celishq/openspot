# Keep a timeline

The timeline keeps each thing your spot adds, such as a mood or a copy, as an entry with its time.

## Add an entry

Use the timeline for things that happen one after another, which people look back on. Moods keeps how you feel through
the day. It needs `timeline` in `[uses]`:

```toml
main = "moods.sh"
title = "Moods"
icon = "face.smiling"

[uses]
timeline = "Keeps each mood with its time."
```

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

When people press Good, `openspot timeline add` keeps one entry and prints its id. An item, good, then shows under the
two moods. The sheet lists the last five.

An entry holds one value: `text=`, `url=`, or `file=` once for each file. The command takes it as words or as lines on
stdin, and adds nothing without one.

## Describe an entry

These keys of `openspot timeline add` say how an entry shows and where it sorts:

- `title=`, `detail=` and `icon=` draw it, and `app=` names the bundle ID of the app it came from.
- `key=` names the entry. An add with the same key moves that entry to the top with the new value. So when people
  press Good again, the item moves to the top instead of showing twice.
- `tag=` adds a tag, once for each tag.
- `at=` sets a past time in ISO 8601. Without it, the entry takes the time of the add.

## Keep a peek with an entry

A [peek](../show/peek.md) on stdin after the value is kept with the entry. The timeline keeps a copy of each picture of
the peek; [Who may call](../reference/spot-toml.md#who-may-call) says which buttons it keeps. By default, a peek over 8 KB fails, and the entry is kept
without it.

## List your entries

`openspot timeline list` prints your spot's entries, newest first. Each is an item with its `kind` and its kept peek:

```sh
openspot timeline list --limit 5
```

[The guide of timeline](../../app/Help/timeline.md) has every flag and search word.

## Know what lasts

An entry lasts 30 days by default, and [Keep and pause](../../app/Help/timeline.md#keep-and-pause) says which files it
keeps a copy of. To take an entry out, run `openspot timeline forget <id>`.
`openspot timeline restore <id>` brings it back within 10 minutes.

## Keep each event

A spot with the use `timeline` gets every event of its `[on]`, even while the panel is closed. So it can keep each one
as it comes. The Clipboard spot keeps each copy this way:

```text
openspot.clipboard.change) openspot clipboard read --blocks | openspot timeline add >/dev/null ;;
```

## Read another spot's timeline

A spot reads only its own timeline by default. `--spot <id>` reads another spot's, and `--all` reads every timeline.
Both need `spots` in `[uses]`.

While a spot that read a timeline has its sheet open, another spot's add to that timeline runs its `show` again.

## See also

- [Keep your own data](data.md) keeps a value that has no time.
- [Answer when the Mac changes](../react/mac-events.md) runs your spot on an event.
- [The guide of timeline](../../app/Help/timeline.md) has every command of the timeline.
