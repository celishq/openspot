# Run every minute or on a schedule

A spot can run without anyone pressing it: every minute to keep its card fresh, at set times such as each weekday at
9:25, or once, at a time it picks.

The examples on this page come from Stand-up, a spot that counts down to your 9:30 stand-up and reminds you at 9:25.
Each section shows only the lines it adds, and [the whole spot](#the-whole-spot) is at the end.

## Keep the card up to date

Use `every` when what your spot shows goes stale with time, such as a countdown. Stand-up asks for a run each minute in
the `[on]` table of its `spot.toml`:

```toml
[on]
every = 60
```

`every = 60` runs `standup.sh every` each 60 seconds while the spot shows. The run prints what to show, as `show` does,
so `standup.sh` answers both words the same way:

```sh part
show | every)
  left=$(date '+%H %M' | awk '{ print 9 * 60 + 30 - ($1 * 60 + $2) }')
  if [ "$left" -gt 0 ]; then
    printf 'frame=\ndetail=in %s min\n' "$left"
  else
    printf 'frame=\ndetail=Done for today\n'
  fi
  ;;
```

<!-- card: wide -->
![Stand-up's wide card, which shows in 85 min.](../images/standup-card.png)

At 8:05, the card shows in 85 min. A new spot's card starts off the panel. To add it, use Arrange, or run:

```sh
openspot panel top standup
```

## Run at set times

The countdown helps only while you look at the panel, but the reminder at 9:25 must come even when you don't. Use
`schedule` for work that must happen at a time, even with the panel closed. Each entry is a cron line of minute, hour,
day, month and weekday. Stand-up adds one to `[on]`:

```toml
schedule = ["25 9 * * 1-5"]
```

So `standup.sh schedule` runs at 9:25 from Monday to Friday, and sends a notification that says Stand-up in 5 minutes:

```sh part
schedule) openspot notify "Stand-up in 5 minutes" ;;
```

The run gets the line that came due; see [What each word gets](../reference/protocol.md#what-each-word-gets).

Unlike `every`, a scheduled run may change the Mac. [The words](../reference/protocol.md#the-words) gives the mode of
each word, and what happens to a time missed while your Mac slept.

When you put a spot in your spots folder yourself, Openspot asks you to allow its schedule; see
[A spot that had no review](../../TRUST.md#a-spot-that-had-no-review).

## Run once, at a time

A cron line fits a time that repeats, such as each weekday at 9:25. For a time that comes once, such as an hour from
now, use a timer. Its time can come from people or from data. Any run of your spot can add one.
The timer runs an [action](../act/actions.md) of your spot at that time, even after a restart. It needs `timer` in
`[uses]`:

```sh
openspot timer add 2026-11-24T09:25:00+01:00 remind words="Stand-up in 5 minutes"
```

[What your spot keeps](../reference/commands-keep.md) lists the commands that list and remove timers.

## The whole spot

<details>
<summary>Stand-up</summary>

`standup.spot/spot.toml`:

```toml
main = "standup.sh"
title = "Stand-up"
icon = "person.3"

[on]
every = 60
schedule = ["25 9 * * 1-5"]
```

`standup.spot/standup.sh`:

```sh
#!/bin/sh
case "$1" in
  show | every)
    left=$(date '+%H %M' | awk '{ print 9 * 60 + 30 - ($1 * 60 + $2) }')
    if [ "$left" -gt 0 ]; then
      printf 'frame=\ndetail=in %s min\n' "$left"
    else
      printf 'frame=\ndetail=Done for today\n'
    fi
    ;;
  schedule) openspot notify "Stand-up in 5 minutes" ;;
esac
```

</details>

## See also

- [Answer when the Mac changes](mac-events.md) runs your spot when the Mac changes, not at a time.
- [Use the Mac](../connect/the-mac.md) has the other commands a run can use.
- [`[on]`](../reference/spot-toml.md#on) lists every key of `[on]`.
