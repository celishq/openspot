# Run every minute or on a schedule

You'll build Stand-up. Its card counts down the minutes to your 9:30 stand-up. At 9:25 each weekday, a notification
reminds you, even when the panel is closed.

## Make the spot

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

A new spot's card starts off the panel, so add Stand-up in Arrange, or run `openspot panel top standup`. At 8:05, the
card shows in 85 min. At 9:25 on a weekday, a notification says Stand-up in 5 minutes.

## How it works

`every = 60` runs `standup.sh every` every 60 seconds while the spot shows. It prints what to show, as `show` does.

`schedule` runs `standup.sh schedule` at each cron line, shown or not, and may change the Mac.
[Words Openspot calls](../reference/spot-toml.md#words-openspot-calls) gives the mode of each word.

A cron line is minute, hour, day, month and weekday, so `"25 9 * * 1-5"` is 9:25 from Monday to Friday. The run gets
the line that came due, and the seconds since it was due:

```ini
input.openspot.cron=25 9 * * 1-5
input.openspot.late=0
```

A time missed while your Mac slept runs once when it wakes.

A spot you put in your spots folder yourself, not by an install, had no review. So at its first due time, Openspot
asks you to allow its schedule, and the run waits for your click. Openspot remembers your yes.

## Run once, at a time

To run once, such as an hour from now, add a timer from any run. It runs an [action](../act/actions.md) of your spot
at that time, even after a restart, and needs `timer` in `[uses]`:

```text
openspot timer add 2026-11-24T09:25:00+01:00 remind words="Stand-up in 5 minutes"
```

`openspot timer list` prints your spot's timers, and `openspot timer remove <id>` removes one.

## Next

- [Answer when the Mac changes](mac-events.md)
- [Use the Mac: clipboard, screen, timers](../connect/the-mac.md)
