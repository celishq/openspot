# Answer when the Mac changes

A spot can run when something on the Mac changes, such as the power source.

To hear an event, name it in `[on]`. Openspot then runs your spot with the event's name as the word. A run for an event
is a reaction, and it may do less than a run that people start.

## Run when an event comes

Use an event when what your spot shows depends on the Mac, such as Power, which shows whether your Mac runs on power or
on battery. Its `power.spot/spot.toml` names the event:

```toml
main = "power.sh"
title = "Power"
icon = "bolt"

[on]
"openspot.panel.open" = true
"openspot.power.change" = true
```

When the power changes, Openspot runs `power.sh openspot.power.change`. The script reads the new value on stdin and
prints what to show, as it does for `show`:

```sh
#!/bin/sh
case "$1" in
  show) pmset -g batt | grep -q "'AC Power'" && power=ac || power=battery ;;
  openspot.power.change) power=$(sed -n 's/^input.openspot.value=//p') ;;
  *) exit 0 ;;
esac
if [ "$power" = ac ]; then
  printf 'item=power\ntitle=On power\nicon=powerplug\n'
else
  printf 'item=power\ntitle=On battery\nicon=battery.50\n'
fi
```
![Power's sheet, with On power and a plug icon.](../images/power.png)

Power shows On power. When you pull the cable while it's open, it shows On battery at once. The new value came on stdin as one
line:

```ini
input.openspot.value=battery
```

An event of the Mac reaches your spot only while it shows.
[Words Openspot calls](../reference/spot-toml.md#words-openspot-calls) lists each event and when it comes.
[What each word gets](../reference/protocol.md#what-each-word-gets) lists its values.

## Catch up when the panel opens

Use `openspot.panel.open` when your spot may miss a change while it doesn't show. `"openspot.panel.open" = true` runs
`show` each time the panel opens, with `input.openspot.event=openspot.panel.open`. So Power is right even after a change
it missed.

A sheet works the same way. When people open your sheet, Openspot runs `show` again only if the last run was 5 seconds
ago or more. To run it at each open, add the event to `[on]`:

```toml
[on]
"openspot.sheet.open" = true
```

## Run only for some values

To skip the values your spot doesn't need, give a regular expression in place of `true`. Your spot then runs only for
the values that match:

```toml
[on]
"openspot.power.change" = "^battery$"
```

## Hear Calendar and Reminders

`openspot.calendar.change` and `openspot.reminders.change` come once after a burst of changes, such as a sync. They come
only once people allow Openspot to read Calendar or Reminders. Each says only that something changed, so read what you
need with `openspot calendar events` or `openspot reminders due`, as [its guide](../../app/Help/calendar.md) shows.

## What a reaction may do

A reaction may change the Mac with the commands its `[uses]` names. It may also run an action of a spot it binds, and
write its own data. Openspot keeps each reaction in the Timeline.

A reaction may open a view, a form or a sheet only when something people did, such as a press, started its chain. In a reaction to the Mac,
a timer or a schedule, a command that would open one fails. To reach people there, use the
[`notify` command](../connect/the-mac.md#tell-people):

```text
a press in Focus ─▶ finish ─▶ emit finished ─▶ Streak's reaction    may open a sheet
an install ─▶ openspot.spot.install ─────────▶ your reaction        may open a sheet
openspot.power.change, every, schedule ──────▶ your reaction        notify only
```

## See also

- [Run every minute or on a schedule](on-a-schedule.md) runs your spot at a time, not at a change.
- [Tell other spots what happened](../connect/other-spots.md#tell-other-spots-what-happened) hears the events of
  another spot.
- [How it takes it](../connect/attachments.md#how-it-takes-it) takes a file dropped on your card, which isn't an event.
