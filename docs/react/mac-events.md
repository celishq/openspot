# Answer when the Mac changes

Some things your spot shows change on their own, such as the power source or your calendar. Your spot can run each time
one changes, so it's right when people look.

The examples on this page come from Power, a spot that shows whether your Mac runs on power or on battery. Each section
shows only the lines it adds, and [the whole spot](#the-whole-spot) is at the end.

## Run when an event comes

Use an event when what your spot shows depends on the Mac. Power names the event in the `[on]` table of its
`spot.toml`:

```toml
[on]
"openspot.power.change" = true
```

When the power changes, Openspot runs `power.sh openspot.power.change`, with the new value on stdin as one line:

```ini
input.openspot.value=battery
```

The script reads it with `value`, from the [shell helper](../reference/protocol.md#the-shell-helper):

```sh part
openspot.power.change) power=$(value openspot.value) ;;
```

Then it prints what to show from `$power`, as it does for `show`:

```sh part
if [ "$power" = ac ]; then
  printf 'item=power\ntitle=On power\nicon=powerplug\n'
else
  printf 'item=power\ntitle=On battery\nicon=battery.50\n'
fi
```

![Power's sheet, with On power and a plug icon.](../images/power.png)

Power shows On power. When you pull the cable while it's open, it shows On battery at once.

[When an event reaches your spot](../reference/protocol.md#when-an-event-reaches-your-spot) says when each event
comes, and [What each word gets](../reference/protocol.md#what-each-word-gets) lists its values.

## Catch up when the panel opens

Use `openspot.panel.open` when your spot may miss a change while it doesn't show, since a card is only as fresh as its
last run. Power adds it to `[on]`:

```toml
"openspot.panel.open" = true
```

This runs `show` each time the panel opens, with `input.openspot.event=openspot.panel.open`. Power's `show` asks the Mac
itself, so it's right even after a change it missed:

```sh part
show) pmset -g batt | grep -q "'AC Power'" && power=ac || power=battery ;;
```

A sheet works the same way. To run `show` at each open of your sheet, not only
[when the last run is old](../reference/protocol.md#when-each-word-comes), add the event to `[on]`:

```toml
[on]
"openspot.sheet.open" = true
```

## Run only for some values

A spot that warns you only on battery needs one value of the power source. To run only for some values, give a regular
expression in place of `true`. Your spot then runs only for the values that match it:

```toml
[on]
"openspot.power.change" = "^battery$"
```

## Skip an event while your spot is hidden

An event runs your spot even while the panel is closed, so a spot can act on it, such as log it or quit an app. Power
only draws the power source, so a run while nobody looks is wasted. To skip an event while your spot is hidden,
name it in `skip-while-hidden`:

```toml
[on]
"openspot.power.change" = true
skip-while-hidden = ["openspot.power.change"]
```

Power still [catches up when the panel opens](#catch-up-when-the-panel-opens).

## Hear Calendar and Reminders

`openspot.calendar.change` and `openspot.reminders.change` bring no value. They say only that something changed, so
read what you need with `openspot calendar events` or `openspot reminders due`, as
[the guide of calendar](../reference/calendar-and-reminders.md) shows.
[When each word comes](../reference/protocol.md#when-each-word-comes) says when they come.

## Act when the Mac sleeps or a display changes

Four events always run your spot, and `skip-while-hidden` can't skip them: `openspot.mac.sleep`, `openspot.mac.wake`,
`openspot.display.sleep` and `openspot.display.wake`. Lamp turns a Bluetooth lamp off before the Mac sleeps, and with its display:

```toml
[uses]
bluetooth = "Turns the lamp off and on."
power = "Turns the lamp off before the Mac sleeps."

[on]
"openspot.mac.sleep" = true
"openspot.display.sleep" = "^Studio Display$"
"openspot.display.wake" = "^Studio Display$"
```

```text
#!/bin/sh
lamp=867F4A51-4291-28FF-1E13-7417F6DBC2E8
power=932C32BD-0002-47A2-835A-A8D455B859DD
case "$1" in
  openspot.mac.sleep | openspot.display.sleep) openspot bluetooth write "$lamp" "$power=00" ;;
  openspot.display.wake) openspot bluetooth write "$lamp" "$power=01" ;;
esac
```

The Mac waits for the run of `openspot.mac.sleep`, 6 seconds at most for all spots together, so it needs `power` in
`uses`. A display event brings the display's name as its value, so a regular expression picks the displays.

- `openspot.mac.sleep` and `openspot.mac.wake` come only with a full wake, not when the Mac wakes by itself, such as
  for Power Nap.
- `openspot.display.wake` comes only when a person is there, not when a notification lights the display.
- After `openspot.mac.sleep`, each display counts as dark, so a wake brings `openspot.display.wake` alone.
- When you wake the Mac while it falls asleep and then touch nothing, macOS finishes the sleep with no word to any app.
  Openspot then runs `openspot.mac.sleep` once more, 3 seconds before, and that sleep doesn't wait.

When you put a spot in your spots folder yourself, Openspot holds its first run of these events, as it holds a
[schedule](on-a-schedule.md#run-at-set-times), until you allow it from its notification.

## Act when a window opens or closes

`openspot.window.open` and `openspot.window.close` run your spot with the bundle ID of the window's app, so a regular
expression picks the apps. They need `windows` in `uses`:

```toml
[uses]
windows = "Sees when a window closes."

[on]
"openspot.window.close" = "^com[.]apple[.]Safari$"
```

- A window is a normal window or a dialog of an app in the Dock. A menu, a tooltip, a sheet and a floating panel are none.
- A window that people hide or minimize stays open.
- When you turn your spot on, the windows that are open bring no event. A window on another Space that Openspot hasn't
  seen yet brings none when it closes.
- No event comes while the screen is locked.
- Openspot holds the first run of these events too, for a spot you put in your spots folder yourself.

## What a reaction may do

A run for an event is a reaction, and it can come while you're busy with something else. So a reaction may open a
view, a form or a sheet only when something people did, such as a press, started its chain. In a reaction to the Mac, a
timer or a schedule, a command that would open one fails. To reach people there, use the
[`notify` command](../connect/the-mac.md#tell-people):

```text
a press in Focus ─▶ finish ─▶ emit finished ─▶ Streak's reaction    may open a sheet
an install ─▶ openspot.spot.install ─────────▶ your reaction        may open a sheet
openspot.power.change, every, schedule ──────▶ your reaction        notify only
```

[What a reaction may do](../reference/protocol.md#what-a-reaction-may-do) lists what else it may do.

## The whole spot

<details>
<summary>Power</summary>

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
. "$OPENSPOT_SH"
case "$1" in
  show) pmset -g batt | grep -q "'AC Power'" && power=ac || power=battery ;;
  openspot.power.change) power=$(value openspot.value) ;;
  *) exit 0 ;;
esac
if [ "$power" = ac ]; then
  printf 'item=power\ntitle=On power\nicon=powerplug\n'
else
  printf 'item=power\ntitle=On battery\nicon=battery.50\n'
fi
```

</details>

## See also

- [Run every minute or on a schedule](on-a-schedule.md) runs your spot at a time, not at a change.
- [Tell other spots what happened](../connect/other-spots.md#tell-other-spots-what-happened) hears the events of
  another spot.
- [How it takes it](../connect/attachments.md#how-it-takes-it) takes a file dropped on your card, which isn't an event.
