# Keep a timeline

The timeline keeps things with the time they happened, such as each copy you make or each mood you log. People look back
on it in the Timeline, and your spot can list its own entries.

Moods keeps how you feel through the day.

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

![Moods' sheet, with Good and Tired, and two moods kept in the timeline under them.](../images/moods.png)

`press` adds an entry. Its `key=` names it, so when people press Good again the same day, the entry moves to the top
instead of showing twice. [timeline add](../reference/commands-keep.md#timeline-add) lists every key.

`show` lists the last five entries as items. `sed` starts each id with `past-`, so a press on a past mood adds nothing.

## Handle a locked Timeline

The Timeline [locks](../reference/commands-keep.md#timeline-lock) when nobody reads it for a while, and `list`
then fails with exit code 3. Moods shows an item in place of the past moods. Return on it runs `openspot timeline unlock`,
which asks for Touch ID, and the moods show again.

## Keep a peek with an entry

An entry can hold more than its text. A [peek](../show/peek.md) on stdin after the value is kept with the entry, and
`timeline list` prints it again.

## Keep each event

Your spot can add an entry when an event comes, even while the panel is closed. Name the event in
[`[on]`](../react/mac-events.md), then keep what it brings:

```sh norun
openspot.clipboard.change) openspot clipboard read --blocks | openspot timeline add >/dev/null ;;
```

## Read another spot's timeline

`openspot timeline list --spot <id>` reads another spot's entries. It needs
[`spots`](../reference/spot-toml.md#usesspots-and-usesapp), which then counts as reading what you do, so name only the spots
you read in `[uses.spots]`.

## See also

- [timeline list](../reference/commands-keep.md#timeline-list) has every flag and search word, and
  [timeline add](../reference/commands-keep.md#timeline-add) says how long an entry lasts.
- [Keep your own data](data.md) keeps a value that has no time.
