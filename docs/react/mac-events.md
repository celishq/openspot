# Answer when the Mac changes

You'll build Power, which shows whether your Mac runs on power or on battery. Pull the cable, and it changes at once.

## Make the spot

`power.spot/spot.toml`:

```toml
title = "Power"
icon = "bolt"

[on]
"panel.open" = true
"power.change" = true
```

`power.spot/power.sh`:

```sh
#!/bin/sh
case "$1" in
  show) pmset -g batt | grep -q "'AC Power'" && power=ac || power=battery ;;
  power.change) power=$(sed -n 's/^input.value=//p') ;;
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

When the power changes, Openspot runs `power.sh power.change` and sends what changed on stdin:

```ini
input.value=battery
```

Your script prints what to show, as `show` does. Openspot runs it only while the spot shows: its card in the open
panel, its sheet, its float or the menu bar. So an event costs nothing while the panel is closed. A spot with
`timeline` in its `uses` gets its events at all times, so its [timeline](../remember/timeline.md) misses nothing.

`"panel.open" = true` runs `show` each time the panel opens, so Power is right even after a change it missed.
That run gets `input.event=panel.open` on stdin.

When people open your sheet, Openspot runs `show` again only if the last run was 5 seconds ago or more.
`"sheet.open" = true` runs it each time the sheet opens.

An event's run only shows. It can't change the Mac or open anything, so a command such as `openspot clipboard copy`
fails in it. It can write to Openspot, such as `openspot timeline add`. Four events are the exception; see
[Act when the Mac sleeps or a display changes](#act-when-the-mac-sleeps-or-a-display-changes).

To answer only some values, give a regular expression instead of `true`:

```toml
[on]
"power.change" = "^battery$"
```

## Act when the Mac sleeps or a display changes

Four events run your spot whether it shows or not, and their run can change the Mac, as a `schedule` run can. You'll
build Lamp, which turns a Bluetooth lamp off before the Mac sleeps and with its display.

`lamp.spot/spot.toml`:

```toml
title = "Lamp"
icon = "lightbulb"
uses = ["bluetooth", "power"]

[on]
"mac.sleep" = true
"display.sleep" = "^Studio Display$"
"display.wake" = "^Studio Display$"
```

`lamp.spot/lamp.sh`:

```text
#!/bin/sh
lamp=867F4A51-4291-28FF-1E13-7417F6DBC2E8
power=932C32BD-0002-47A2-835A-A8D455B859DD
case "$1" in
  mac.sleep | display.sleep) openspot bluetooth write "$lamp" "$power=00" ;;
  display.wake) openspot bluetooth write "$lamp" "$power=01" ;;
esac
```

Openspot runs `lamp.sh mac.sleep` before the Mac sleeps, and the Mac waits until the run ends, 6 seconds at most for all
spots together. `mac.sleep` needs `power` in `uses`, since it holds the Mac awake that long. A run of `display.sleep`
or `display.wake` gets the name of the display as `input.value`, and a regular expression picks the displays.

| Event           | Comes |
| --------------- | ----- |
| `mac.sleep`     | Before a sleep that follows a full wake. A sleep after the Mac woke by itself, such as for Power Nap, runs nothing. |
| `mac.wake`      | When the Mac wakes in full, not when it wakes by itself. |
| `display.sleep` | When a display goes dark: it sleeps, its cable comes out, or `openspot display off` turns it off. |
| `display.wake`  | When a display lights and a person is there. A display that a notification lights while the Mac sleeps runs nothing. |

`mac.wake` comes only with a full wake, so a person who comes back before the Mac slept brings `display.wake` alone.
After `mac.sleep`, each display counts as dark, so a wake brings `display.wake` and no `display.sleep` came before it.
When a person wakes the Mac in the half minute it takes to fall asleep and then touches nothing, the Mac finishes its
sleep with no word to any app. Openspot then runs `mac.sleep` once more, 3 seconds before, and that sleep doesn't wait.

Openspot holds the first run of a spot that it has not reviewed with you, as it holds a
[schedule](on-a-schedule.md), and a toast asks you to allow it.

## Take a dropped file

`drop` lists the kinds of file people can drop on your card, such as `["png", "jpg"]`, `["folder"]` or `["*"]`. A [type](../reference/blocks.md#items), `image`, `video` or `audio`, stands for each of its endings:

```toml
[on]
drop = ["png", "jpg"]
```

Openspot runs `<script> drop` once, with one `input.file=` line for each file.

## The events

| Event              | `input.value`                   | Comes                                                  |
| ------------------ | ------------------------------- | ------------------------------------------------------ |
| `panel.open`       | none, runs `show`               | Each time the panel opens.                             |
| `app.launch`       | none                            | Once when Openspot starts, shown or not.               |
| `clipboard.change` | none                            | When the clipboard changes.                            |
| `app.front`        | its bundle ID                   | When another app comes to the front.                   |
| `power.change`     | `ac`, `battery` or `ups`        | When the power source or the battery's percent changes. |
| `screen.wake`      | none                            | When the screen wakes.                                 |
| `disk.mount`       | its path                        | When a disk mounts.                                    |
| `device.connect`   | its name                        | When a USB device connects.                            |
| `calendar.change`  | none                            | When an event of your calendars, from yesterday through the days your spot names, changes. |
| `reminders.change` | none                            | When a reminder that is due through the days your spot names, or done since yesterday, changes. |
| `system.load`      | `cpu=<percent> memory=<percent>` | Every 5 seconds.                                       |
| `mac.sleep`        | none                            | Before the Mac sleeps, shown or not.                   |
| `mac.wake`         | none                            | When the Mac wakes in full, shown or not.              |
| `display.sleep`    | its name                        | When a display goes dark, shown or not.                |
| `display.wake`     | its name                        | When a display lights, shown or not.                   |

macOS tells no app when the clipboard changes, so Openspot looks for a new copy: each half second while the panel shows,
each second while you use the Mac, and each 10 seconds after half a minute with no key or click. It looks at once when
another app comes to the front, and not at all while the screen sleeps or is locked.

Give either the days ahead that your spot reads, as it passes them to `--days`, such as `"calendar.change" = { days = 30 }`;
`true` reaches 14 days. See
[`[on]`](../reference/spot-toml.md#on).

`calendar.change` and `reminders.change` come once after a burst of changes, such as a sync, and only once the person has
allowed Openspot to read Calendar or Reminders. They say only that something changed: read what you need with
`openspot calendar events` or `openspot reminders due`, as [its guide](../../app/Help/calendar.md) shows.

## Next

- [Run every minute or on a schedule](on-a-schedule.md)
- [Answer as people type](typing.md)
