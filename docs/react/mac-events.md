# Answer when the Mac changes

You'll build Power, which shows whether your Mac runs on power or on battery. Pull the cable, and it changes at once.

## Make the spot

`power.spot/spot.toml`:

```toml
main = "power.sh"
title = "Power"
icon = "bolt"

[on]
"openspot.panel.open" = true
"openspot.power.change" = true
```

`power.spot/power.sh`:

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

Open Power. It shows On power. Pull the cable while it's open, and it shows On battery.

## How it works

When the power changes, Openspot runs `power.sh openspot.power.change` with the new value on stdin. Your script prints
what to show, as it does for `show`:

```ini
input.openspot.value=battery
```

`"openspot.panel.open" = true` runs `show` each time the panel opens, with `input.openspot.event=openspot.panel.open`.
So Power is right even after a change it missed.

When people open your sheet, Openspot runs `show` again only if the last run was 5 seconds ago or more.
`"openspot.sheet.open" = true` runs it each time the sheet opens.

A regular expression in place of `true`, such as `"openspot.power.change" = "^battery$"`, runs your spot only for the
values that match.

[Words Openspot calls](../reference/spot-toml.md#words-openspot-calls) lists each event, when it comes and which spots
hear it. [What each word gets](../reference/protocol.md#what-each-word-gets) lists its values. You hear an event of
another spot the same way, as `<binding>.<event>`; see
[Tell other spots what happened](../connect/other-spots.md#tell-other-spots-what-happened).

`openspot.calendar.change` and `openspot.reminders.change` come once after a burst of changes, such as a sync, and only
once people allow Openspot to read Calendar or Reminders. They say only that something changed. Read what you need
with `openspot calendar events` or `openspot reminders due`, as [its guide](../../app/Help/calendar.md) shows.

## What a reaction may do

A run for an event is a reaction. It may change the Mac with the commands its `[uses]` names, run an action of a spot it
binds, and write its own data. Openspot keeps each reaction in the timeline.

A reaction may open a view, a form or a sheet only when a person's act started its chain. In a reaction to the Mac, a
timer or a schedule, a command that would open one fails. Tell people with the
[`notify` command](../connect/the-mac.md#tell-people) instead.

```text
a press in Focus ─▶ finish ─▶ emit finished ─▶ Streak's reaction    may open a sheet
an install ─▶ openspot.spot.install ─────────▶ your reaction        may open a sheet
openspot.power.change, every, schedule ──────▶ your reaction        notify only
```

A file dropped on your card isn't an event. It goes to an action whose input has the type `[file]`, as
[How it takes it](../connect/attachments.md#how-it-takes-it) shows.

## Next

- [Run every minute or on a schedule](on-a-schedule.md)
- [Answer as people type](typing.md)
