# Answer when the Mac changes

You'll build Power, which shows whether your Mac runs on power or on battery. Pull the cable, and it changes at once.

## Make the spot

`power.spot/spot.toml`:

```text
main = "power.sh"
title = "Power"
icon = "bolt"

[on]
"openspot.panel.open" = true
"openspot.power.change" = true
```

`power.spot/power.sh`:

```text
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

Open Power. It shows On power. Pull the cable while it's open, and it shows On battery.

## How it works

When the power changes, Openspot runs `power.sh openspot.power.change` and sends what changed on stdin:

```ini
input.openspot.value=battery
```

Your script prints what to show, as `show` does.
[Words Openspot calls](../reference/spot-toml.md#words-openspot-calls) says when each event reaches your spot, and which
spots, such as one that keeps a [timeline](../remember/timeline.md), get it at all times.

`"openspot.panel.open" = true` runs `show` each time the panel opens, so Power is right even after a change it missed.
That run gets `input.openspot.event=openspot.panel.open` on stdin.

When people open your sheet, Openspot runs `show` again only if the last run was 5 seconds ago or more.
`"openspot.sheet.open" = true` runs it each time the sheet opens.

To answer only some values, give a regular expression instead of `true`:

```text
[on]
"openspot.power.change" = "^battery$"
```

## What a reaction may do

A run for an event is a reaction, and it may act. It may change the Mac with the commands its `[uses]` names, such as
`openspot clipboard copy`. It may run an action of a spot it binds, and write its own data. Openspot keeps each
reaction in the timeline.

A reaction to the Mac, a timer or a schedule never opens a view, a form or a sheet, since nobody pressed anything. A
command that would open one fails in it. Tell the person with the
[`notify` command](../connect/the-mac.md#tell-the-person) instead.

A reaction may open a sheet or a form only when a person's act started its chain:

```text
a press in Focus ─▶ finish ─▶ emit finished ─▶ Streak's reaction    may open a sheet
an install ─▶ openspot.spot.install ─────────▶ your reaction        may open a sheet
openspot.power.change, every, schedule ──────▶ your reaction        notify only
```

A file dropped on your card is no event. It reaches an action whose input has type `[file]`, as
[Attach what people work on](../connect/attachments.md#how-it-takes-it) shows.

## The events

Each event of Openspot is heard in `[on]` by its name, which starts with `openspot.`. An event of another spot is heard the same way, as `<binding>.<event>`,
once your spot binds that spot ([Tell other spots what happened](../connect/other-spots.md#tell-other-spots-what-happened)).
A value comes as `input.openspot.value`, except the two of `openspot.system.load`.
[Words Openspot calls](../reference/spot-toml.md#words-openspot-calls) gives the mode of each event and when it comes.

| Event              | Values                          | Comes                                                  |
| ------------------ | ------------------------------- | ------------------------------------------------------ |
| `openspot.panel.open`       | none, runs `show`               | Each time the panel opens.                             |
| `openspot.app.launch`       | none                            | Once when Openspot starts.                             |
| `openspot.clipboard.change` | none                            | When the clipboard changes.                            |
| `openspot.app.front`        | its bundle ID                   | When another app comes to the front.                   |
| `openspot.power.change`     | `ac`, `battery` or `ups`        | When the power source or the battery's percent changes. |
| `openspot.screen.wake`      | none                            | When the screen wakes.                                 |
| `openspot.disk.mount`       | its path                        | When a disk mounts.                                    |
| `openspot.device.connect`   | its name                        | When a USB device connects.                            |
| `openspot.calendar.change`  | none                            | When an event of your calendars, from yesterday through the days your spot names, changes. |
| `openspot.reminders.change` | none                            | When a reminder that is due through the days your spot names, or done since yesterday, changes. |
| `openspot.system.load`      | `input.openspot.cpu`, `input.openspot.memory`, each a percent | Every 5 seconds.                 |

macOS tells no app when the clipboard changes, so Openspot looks for a new copy: each half second while the panel shows,
each second while you use the Mac, and each 10 seconds after half a minute with no key or click. It looks at once when
another app comes to the front, and not at all while the screen sleeps or is locked.

Give either the days ahead that your spot reads, as it passes them to `--days`, such as `"openspot.calendar.change" = { days = 30 }`;
`true` reaches 14 days. See
[`[on]`](../reference/spot-toml.md#on).

`openspot.calendar.change` and `openspot.reminders.change` come once after a burst of changes, such as a sync, and only once the person has
allowed Openspot to read Calendar or Reminders. They say only that something changed: read what you need with
`openspot calendar events` or `openspot reminders due`, as [its guide](../../app/Help/calendar.md) shows.

## Next

- [Run every minute or on a schedule](on-a-schedule.md)
- [Answer as people type](typing.md)
