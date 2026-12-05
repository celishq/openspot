# Run every minute or on a schedule

You'll build Stand-up. Its card counts down the minutes to your 9:30 stand-up, and at 9:25 on each weekday a notification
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

```text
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
  schedule) openspot notify --level needs-you "Stand-up in 5 minutes" ;;
esac
```

A new spot's card starts off the panel, so add Stand-up's card in Arrange, or run `openspot panel top standup`. At 8:05, the card shows Stand-up, with in 85 min under
it. At 9:25 on a weekday, a notification says Stand-up in 5 minutes, and it stays until you close it.

## How it works

`every = 60` runs `standup.sh every` each 60 seconds, but only while the spot shows: its card in the open panel, its
sheet, its float or the menu bar. When nothing shows it, nothing runs.

`every` is a read, as `show` is: it prints what to show and changes nothing. Here that's the `detail` of the `frame=` block, the line under the
card's title. [A value on the card](../show/the-card.md) says more.

`schedule` runs `standup.sh schedule` at each time it names, whether the spot shows or not. It is an act: it may
change the Mac, and Openspot keeps it in the timeline. Each line is cron: minute,
hour, day, month and weekday. `"25 9 * * 1-5"` is 9:25 from Monday to Friday. A spot can have several lines, and the
run gets the line that came due on stdin:

```ini
input.cron=25 9 * * 1-5
input.late=0
```

`late` is the seconds since it was due. A time missed while the Mac slept runs once when it wakes.

`--level needs-you` says that the person must act, so the notification stays. A notification is `info` by default, and
[A notification](../reference/commands.md#a-notification) has its other options.

A spot that you put in your spots folder yourself, not by an install, had no review. At its first due time Openspot
asks you to allow its schedule, and the run waits for your click. Openspot keeps the yes.

## Run once, at a time

For one time only, such as an hour from now, add a timer from any run. It runs an [action](../act/actions.md) of
your spot at that time, even after a restart, and needs `timer` in `uses`:

```text
openspot timer add 2026-11-24T09:25:00+01:00 remind words="Stand-up in 5 minutes"
```

`openspot timer list` prints your spot's timers, and `openspot timer remove <id>` removes one.

## The keys of `[on]`

| Key        | Runs                    | When                                       |
| ---------- | ----------------------- | ------------------------------------------ |
| `every`    | `<script> every`        | Each so many seconds, while the spot shows. |
| `schedule` | `<script> schedule`     | At each cron line, shown or not.           |

## Next

- [Answer when the Mac changes](mac-events.md)
- [Use the Mac: clipboard, screen, timers](../connect/the-mac.md)
