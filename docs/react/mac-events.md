# Answer when the Mac changes

Some things your spot shows change on their own, such as the power source or your calendar. Your spot can run each time
one changes, so it's right when people look.

Power shows whether your Mac runs on power or on battery.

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

![Power's sheet, with On power and a plug icon.](../images/power.png)

When the power changes, Openspot runs `power.sh openspot.power.change` with the new value on stdin, such as
`input.openspot.value=battery`. So when you pull the cable while the sheet is open, it shows On battery at once.

[When each word comes](../reference/protocol.md#when-each-word-comes) lists every event, and
[What each word gets](../reference/protocol.md#what-each-word-gets) its values. An event with no value, such as
`openspot.calendar.change`, says only that something changed, so read what you need with a command.

## Catch up when the panel opens

A card is only as fresh as its last run. With `"openspot.panel.open" = true`, Openspot runs `show` each time the panel opens,
and Power asks the Mac itself. To do the same for your sheet, use `"openspot.sheet.open" = true`.

## Choose which events run your spot

To run only for some values, give a regular expression in place of `true`. To skip an event while your spot is hidden,
since nobody sees what it draws, name it in `skip-while-hidden`:

```toml
[on]
"openspot.power.change" = "^battery$"
skip-while-hidden = ["openspot.power.change"]
```

[When an event reaches your spot](../reference/protocol.md#when-an-event-reaches-your-spot) names the events that you can't
skip.

## Act when the Mac sleeps or a display changes

Lamp turns a Bluetooth lamp off before the Mac sleeps, and with its display:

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

The Mac waits for the run of `openspot.mac.sleep`, so it needs `power` in `uses`.
[When each word comes](../reference/protocol.md#when-each-word-comes) says what counts as a sleep, a wake or a window.

## Act when a window opens or closes

`openspot.window.open` and `openspot.window.close` bring the bundle ID of the window's app. They need `windows` in `uses`:

```toml
[uses]
windows = "Sees when a window closes."

[on]
"openspot.window.close" = "^com[.]apple[.]Safari$"
```

## See also

- [Run every minute or on a schedule](on-a-schedule.md) runs your spot at a time, not at a change.
- [Tell other spots what happened](../connect/other-spots.md#tell-other-spots-what-happened) hears the events of
  another spot.
- [What a reaction may do](../reference/protocol.md#what-a-reaction-may-do) says when it may open a sheet.
