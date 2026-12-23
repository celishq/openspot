# Run every minute or on a schedule

A spot can run without anyone pressing it: every minute to keep its card fresh, at set times such as each weekday at
9:25, or once, at a time it picks.

Stand-up counts down to your 9:30 stand-up, and reminds you at 9:25.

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

<!-- card: wide -->
![Stand-up's wide card, which shows in 85 min.](../images/standup-card.png)

## Keep the card up to date

Use `every` when what your spot shows goes stale with time. `every = 60` runs `standup.sh every` each 60 seconds while
the spot shows, and the run prints what to show, as `show` does.

A new spot's card starts off the panel. To add it, use Arrange, or run:

```sh
openspot panel top standup
```

## Run at set times

Use `schedule` for work that must happen even with the panel closed. Each entry is a cron line of minute, hour, day, month
and weekday, so `standup.sh schedule` runs at 9:25 from Monday to Friday.

Unlike `every`, a scheduled run is an [act](../reference/protocol.md#the-words), so it may change the Mac. A time missed while
the Mac slept runs once when it wakes. When you put a spot in your spots folder yourself, Openspot asks you to allow its
schedule first.

## Run once, at a time

Any run of your spot can add a timer, such as for an hour from now. The timer runs an [action](../act/actions.md) of your
spot at that time, even after a restart. It needs `timer` in `[uses]`:

```sh
openspot timer add 2026-11-24T09:25:00+01:00 remind words="Stand-up in 5 minutes"
```

[timer add](../reference/commands-keep.md#timer-add) says what a time can be.

## See also

- [Answer when the Mac changes](mac-events.md) runs your spot when the Mac changes, not at a time.
- [`[on]`](../reference/spot-toml.md#on) lists every key of `[on]`.
