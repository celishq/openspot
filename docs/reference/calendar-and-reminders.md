# Calendar and Reminders

The `calendar` and `reminders` commands print items, and the id of each goes to every other verb as it is.
[The Mac](commands-mac.md#calendar-events) has each command and its flags. Here, Today lists the events of today:

```toml
main = "today.sh"
title = "Today"
icon = "calendar"

[uses]
calendar = "Reads your events of today."

[on]
"openspot.panel.open" = true
```

```sh norun
#!/bin/sh
. "$OPENSPOT_SH"
case "$1" in
  show) openspot calendar events ;;
  press) openspot calendar show "$(value openspot.item)" ;;
esac
```

## Items

```text
item=event:3F2A…                     item=reminder:9C41…
title=Standup                        title=Call mom
detail=09:30–09:45 · Work            detail=Late · Yesterday 18:00 · Family
icon=video                           icon=circle
value=true                           tone=bad
start=2026-11-10T09:30:00+01:00      due=2026-11-09T18:00:00+01:00
end=2026-11-10T09:45:00+01:00        list=7D10…
calendar=A8E2…                       color=#FF9500
color=#1BADF8                        done=false
location=Room 4
meeting=https://meet.google.com/abc-defg-hij
```

The `detail` says when and where, in the language of the Mac. `value=true` marks an event that is on now, and `tone=bad`
a late reminder. The other keys hold data, so a view can draw them:

| Key                | Holds                                                                                                                                                                                                                  |
| ------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `start`, `end`     | When an event starts and ends, in ISO 8601 with the offset of its zone.                                                                                                                                                |
| `due`              | When a reminder is due, which a reminder with no due date lacks.                                                                                                                                                       |
| `allday`           | `true` for an event of whole days, or a reminder due on a day with no time.                                                                                                                                            |
| `calendar`, `list` | The id of the calendar of an event, or of the list of a reminder.                                                                                                                                                      |
| `color`            | The colour of that calendar or list, as `#RRGGBB`.                                                                                                                                                                     |
| `location`         | Where an event is.                                                                                                                                                                                                     |
| `meeting`          | The address of a call that the event's address, location or notes hold, such as a Zoom, Meet or Teams link.                                                                                                            |
| `done`             | `true` or `false` on a reminder.                                                                                                                                                                                       |
| `url`              | The link that opens a reminder in Reminders, such as `x-apple-reminderkit://REMCDReminder/9C41…`. Each verb takes it in place of the id, and a row that holds it hands the reminder to the actions that take its link. |
| `page`             | The link that a reminder holds.                                                                                                                                                                                        |
| `notes`            | The notes of a reminder.                                                                                                                                                                                               |

- An id is one word. Pass it on as it is, since its form can change. Each time of a repeating event has its own id.
- Items come in the order of time: an event by its start, and a reminder by its due time.
- A reminder ticked today stays in `reminders due` with `done=true`, in its place, until the day ends, so a second press
  can open it again.

## Add

`calendar add` and `reminders add` find the date in the words, in the languages that macOS knows, and the rest is the
title. `Call mom tomorrow 9am` is a reminder `Call mom` due tomorrow at 9:00.

- An event needs a date. A time with no end lasts one hour, a range such as `13:00-14:30` sets the end, and a day with
  no time makes an event of the whole day.
- A reminder needs no date, and a day with no time is a reminder due on that day.
- A repeat, such as `every Monday`, isn't read, so the item happens once.
- `--dry-run` prints the item with the id `event:new` or `reminder:new`. Use it to show what the words will make before
  people press Return.

## Permissions

- Openspot never asks for Calendars or Reminders when it starts. Outside a show, the first verb asks macOS, and goes on
  with the answer.
- In a show, a verb that hasn't asked yet prints `status=unasked` and ends with code 0, so your spot can offer an item
  that asks.
- When people said no, the verb fails, with `link=` to its pane in Privacy & Security. It never prints an empty list in
  place of one it can't read.
