# Answer when the Mac changes

Some things your spot shows change on their own, such as the power source or your calendar. Your spot can run each time
one changes, so it's right when people look, without checking again and again.

The examples on this page come from Power, a spot that shows whether your Mac runs on power or on battery.

## Run when an event comes

Use an event when what your spot shows depends on the Mac. Power's `power.spot/spot.toml` names the event:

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

Power shows On power. When you pull the cable while it's open, it shows On battery at once. The new value came on
stdin as one line:

```ini
input.openspot.value=battery
```

[When an event reaches your spot](../reference/protocol.md#when-an-event-reaches-your-spot) says when each event
comes, and [What each word gets](../reference/protocol.md#what-each-word-gets) lists its values.

## Catch up when the panel opens

Power's card is only as fresh as its last run. Use `openspot.panel.open` when your spot may miss a change while it
doesn't show. `"openspot.panel.open" = true` runs `show` each time the panel opens, with
`input.openspot.event=openspot.panel.open`. So Power is right even after a change it missed.

A sheet works the same way. To run `show` at each open of your sheet, not only
[when the last one is old](../reference/protocol.md#when-show-runs-again), add the reason to `[on]`:

```toml
[on]
"openspot.sheet.open" = true
```

## Run only for some values

Power wants every change of the power source. A spot that only warns you on battery needs one value, and can skip the
rest. To skip the values your spot doesn't need, give a regular expression in place of `true`. Your spot then runs only for the values that match:

```toml
[on]
"openspot.power.change" = "^battery$"
```

## Hear Calendar and Reminders

Not every event brings its new value, as the power source does. `openspot.calendar.change` and
`openspot.reminders.change` say only that something changed. So read what you need with `openspot calendar events` or
`openspot reminders due`, as [the guide of calendar](../../app/Help/calendar.md) shows.
[When each word comes](../reference/protocol.md#when-each-word-comes) says when they come.

## What a reaction may do

A run for an event is a reaction, and it can come while you're busy with something else, such as when you pull the
cable. So a reaction may open a view, a form or a sheet only when something people did, such as a press, started its
chain. In a reaction to the Mac, a timer or a schedule, a command that would open one fails. To reach people there,
use the
[`notify` command](../connect/the-mac.md#tell-people):

```text
a press in Focus ─▶ finish ─▶ emit finished ─▶ Streak's reaction    may open a sheet
an install ─▶ openspot.spot.install ─────────▶ your reaction        may open a sheet
openspot.power.change, every, schedule ──────▶ your reaction        notify only
```

[What a reaction may do](../reference/protocol.md#what-a-reaction-may-do) lists what else it may do.

## See also

- [Run every minute or on a schedule](on-a-schedule.md) runs your spot at a time, not at a change.
- [Tell other spots what happened](../connect/other-spots.md#tell-other-spots-what-happened) hears the events of
  another spot.
- [How it takes it](../connect/attachments.md#how-it-takes-it) takes a file dropped on your card, which isn't an event.
