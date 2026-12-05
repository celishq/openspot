# Keep a timeline

You'll build Moods, which keeps how you feel through the day. Press a row to add a mood. Openspot keeps each one with
its time in the timeline, and the sheet lists the last five.

## Make the spot

`moods.spot/spot.toml`:

```text
main = "moods.sh"
title = "Moods"
icon = "face.smiling"

[uses]
timeline = "Keeps each mood with its time."
```

`moods.spot/moods.sh`:

```text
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

`openspot timeline add` keeps one entry and prints its id. It takes one value: `text=`, `url=` or `file=`
once for each file. With `title=`, `detail=`, the line under the title, `app=`, the bundle ID of the app it came from, and `icon=` it says how the entry
shows. With no words, it takes the same lines on stdin, and adds nothing when they hold no value.

A [peek](../show/peek.md) on stdin after the value, a `box` with `role=peek` and the blocks under it, is kept with the entry, so
`⌘P` shows it in the Timeline after your spot is gone. Openspot keeps a copy of each picture in it and drops each button
with no `action=`, which would need your spot. By default, a peek of more than 8 KB fails, and the entry is kept without it. `timeline list`
prints the kept peek right after its entry.

`key=` names the entry. An add with the key of an entry the spot kept moves that entry to the top with the new value.

`tag=` adds a tag, once for each tag, such as `tag=work`. `tag:work` in a search keeps the entries of that tag, and
`-tag:work` leaves them out. Openspot tags each failed run of a spot `failure`, and such an entry lists only under
`tag:failure` or `spot:<id>` of its spot.

`at=` sets the time, as ISO 8601, such as `2026-11-20T08:00:00+01:00`, for an entry of the past. Without it, the entry
takes the time of the add.

`openspot timeline list --fold 6h` prints the entries of the last six hours, then the older ones in a group for each part
of today, night from 0:00, morning from 5:00, afternoon from 12:00 and evening from 17:00, which `--parts 5,12,17` changes, each day of this week and each week before, each with its count, its spots, its most common icons and its
newest entries, as the Timeline folds them.

`openspot timeline list` prints your spot's entries, newest first, each as an item with its `kind`, `text`, `url` or `file`:

```ini
item=3f9a2c1b
title=good
spot=moods
at=2026-11-26T10:12:40+01:00
kind=text
text=good
key=2026-11-26-good
```

`--within 1d` keeps the entries of the last day, `--search cafe` the ones that hold each word, the best match first inside each day, where `spot:notes`, `since:7d` or `since:today`, and `sort:oldest` stand for `--about`, `--within` and `--order`, `is:session` keeps the sessions, as `tag:session` does, `tag:work` the entries of a tag and `-tag:work` the others, and `on:2026-11-26`, `on:2026-11-26-morning` or `on:2026-W48` the entries of a day, a part of a day or a week, each read as the start of its value while no space follows the last word, and left out while it can't be right yet, `--order oldest` lists them by time, oldest first, also with a search, `--after <id>` the ones after that entry, for a next page, and `--limit 5` the first
five. By default, a text of more than 16 KB prints its first 16 KB in `text=`, and `openspot timeline get <id>` prints
the whole text.

Openspot writes each session you keep under the spot `openspot`, which `--all --search is:session` prints. A session carries
`tag=session`, and lists, as a failure does, only when a word asks for it or names the spot `openspot`. It carries
`action=session open <id>`, so a press on its row opens it again, as `openspot session open <id>` does. It also
carries `session.spot` and `session.route`, the page it showed, `session.steps`, the pages of its flow, and
`session.text`, the text you typed.

## What lasts

Openspot keeps each entry for as long as Keep for in the Settings of Timeline says, 30 days by default, then drops it
with its day. By default, a file of up to 25 MB on the disk of
your home folder is kept as a copy, so the entry keeps it after people delete the file. `file=` of such an entry names
the copy. A larger file, a folder, or a file on another disk, keeps only its path.

The timeline also stays within 2 GB in all by default. Past that, its oldest entries go first.

`openspot timeline forget <id>` takes an entry out. `openspot timeline restore <id>` brings it back within 10 minutes,
and after that it's gone.

## Keep what happens while the panel is closed

A spot with `timeline` in its `[uses]` gets every event of its `[on]`, as
[Words Openspot calls](../reference/spot-toml.md#words-openspot-calls) says. The Clipboard spot that comes with
Openspot keeps each copy this way:

```text
openspot.clipboard.change) openspot clipboard read --blocks | openspot timeline add >/dev/null ;;
```

## Read another timeline

A spot reads only its own timeline. `--spot clipboard` reads the timeline of the spot `clipboard`, and `--all` reads
every timeline. Both need `context` in `[uses]`, since a timeline holds what people did.

When a spot that read a timeline has its sheet open, an add to that timeline by another spot runs its `show` again, so
the new entry shows.

## Next

- [Keep your own data](data.md)
- [Answer when the Mac changes](../react/mac-events.md)
