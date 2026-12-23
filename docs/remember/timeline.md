# Keep a timeline

The timeline keeps things with the time they happened, such as each copy you make or each mood you log. People look back
on it in the Timeline, and your spot can list its own entries.

The examples on this page come from Moods, a spot that keeps how you feel through the day. Each section shows only the
lines it adds, and [the whole spot](#the-whole-spot) is at the end.

## Add an entry

Use the timeline for things that happen one after another, which people look back on. Moods names `timeline` in
`[uses]` of its `spot.toml`, and its `press` reads the pressed mood with `value`, from the
[shell helper](../reference/protocol.md#the-shell-helper), and adds it to the timeline:

```sh part
mood=$(value openspot.item)
case "$mood" in past-*) exit 0 ;; esac
openspot timeline add text="$mood" key="$(date +%F)-$mood" >/dev/null
```

![Moods' sheet, with Good and Tired, and two moods kept in the timeline under them.](../images/moods.png)

When people press Good, `openspot timeline add` keeps one entry with `text=good`, and prints its id. An item, good,
then shows under the two moods. The sheet lists the last five.

`key=` names the entry, so when people press Good again, the item moves to the top instead of showing twice.
[timeline add](../reference/commands-keep.md#timeline-add) lists every key, such as `title=` and `tag=`.

## Keep a peek with an entry

An entry can hold more than its text. A [peek](../show/peek.md) on stdin after the value is kept with the entry, and
`timeline list` prints it again; [timeline add](../reference/commands-keep.md#timeline-add) says what it keeps.

## List your entries

`openspot timeline list` prints your spot's entries, newest first,
as items, and Moods prints them under its own:

```sh part
past=$(openspot timeline list --limit 5)
if [ $? = 3 ]; then
  printf 'item=locked\ntitle=Your Timeline is locked\nicon=lock\naction=timeline unlock\nclose=false\n'
else
  printf '%s\n' "$past" | sed 's/^item=/item=past-/'
fi
```

`sed` starts each id with `past-`, so a press on a past mood adds nothing.

The timeline [locks](../reference/timeline-and-sessions.md#keep-and-pause) when nobody reads it for a while, and `list`
then fails with exit code 3. Moods shows an item in place of the past moods. Return on it runs `openspot timeline unlock`,
which asks for Touch ID, and the moods show again.

[timeline list](../reference/commands-keep.md#timeline-list) says what each item holds, and
[the guide of timeline](../reference/timeline-and-sessions.md) has every flag and search word.

## Know what lasts

[Keep and pause](../reference/timeline-and-sessions.md#keep-and-pause) says how long an entry lasts and which files it keeps a
copy of. To take an entry out, run `openspot timeline forget <id>`, and to bring it back, run
[`openspot timeline restore <id>`](../reference/commands-keep.md#timeline-restore).

## Keep each event

Moods adds an entry only when people press. Some spots keep what happens while nobody looks, such as each copy you
make. A spot [gets every event](../reference/protocol.md#when-an-event-reaches-your-spot) of its `[on]`, even while the
panel is closed, so it can add an entry for each one. Clipboard keeps each copy this way, in JavaScript:

```sh norun
openspot.clipboard.change) openspot clipboard read --blocks | openspot timeline add >/dev/null ;;
```

## Read another spot's timeline

A spot reads only its own timeline by default. `openspot timeline list --spot <id>` reads another spot's; see
[List](../reference/timeline-and-sessions.md#list). It needs [`spots`](../reference/spot-toml.md#usesspots-and-usesapp), which
then counts as reading what you do, so name only the spots you read in `[uses.spots]`. [timeline list](../reference/commands-keep.md#timeline-list) says when your sheet
shows it again.

## The whole spot

<details>
<summary>Moods</summary>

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
. "$OPENSPOT_SH"
case "$1" in
  show)
    cat <<EOF
item=good
title=Good
close=false

item=tired
title=Tired
close=false

EOF
    past=$(openspot timeline list --limit 5)
    if [ $? = 3 ]; then
      printf 'item=locked\ntitle=Your Timeline is locked\nicon=lock\naction=timeline unlock\nclose=false\n'
    else
      printf '%s\n' "$past" | sed 's/^item=/item=past-/'
    fi
    ;;
  press)
    mood=$(value openspot.item)
    case "$mood" in past-*) exit 0 ;; esac
    openspot timeline add text="$mood" key="$(date +%F)-$mood" >/dev/null
    ;;
esac
```

</details>

## See also

- [Keep your own data](data.md) keeps a value that has no time.
- [Answer when the Mac changes](../react/mac-events.md) runs your spot on an event.
- [The guide of timeline](../reference/timeline-and-sessions.md) has every command of the timeline.
