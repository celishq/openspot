# The Mac

These commands reach the Mac's permissions, calendars, reminders, screen, windows, power, Bluetooth and displays, and read dates, pictures and links:

```sh
openspot calendar events --days 2
openspot reminders due
openspot screen shot
```

| Noun        | Does                                          |
| ----------- | --------------------------------------------- |
| `access`    | Lists and asks for permissions.               |
| `calendar`  | Reads and adds events.                        |
| `reminders` | Reads, adds and ticks reminders.              |
| `screen`    | Takes pictures and recordings of the screen.  |
| `apps`      | Lists your open apps, and quits one.          |
| `window`    | Lists windows, and moves the front one.       |
| `color`     | Asks people for a colour.                     |
| `power`     | Keeps the Mac awake and reads its power.      |
| `bluetooth` | Finds, reads and writes Bluetooth LE devices. |
| `display`   | Lists displays and turns them off and on.     |
| `emoji`     | Lists each emoji.                             |
| `symbols`   | Lists each symbol.                            |
| `date`      | Reads a date from words.                      |
| `translate` | Translates text.                              |
| `image`     | Reads text and codes in a picture.            |
| `link`      | Reads the title and icon of a link.           |

## What each command needs

| Command                | Use         | In a read | Who      |
| ---------------------- | ----------- | --------- | -------- |
| `access list`          | `context`   | Works     | Any spot |
| `access ask`           | `context`   | Fails     | Any spot |
| `access grant`         | `spots`     | Works     | Any spot |
| `calendar events`      | `calendar`  | Works     | Any spot |
| `calendar calendars`   | `calendar`  | Works     | Any spot |
| `calendar add`         | `calendar`  | Dry run   | Any spot |
| `calendar show`        | `calendar`  | Fails     | Any spot |
| `reminders due`        | `reminders` | Works     | Any spot |
| `reminders lists`      | `reminders` | Works     | Any spot |
| `reminders in`         | `reminders` | Works     | Any spot |
| `reminders add`        | `reminders` | Dry run   | Any spot |
| `reminders move`       | `reminders` | Dry run   | Any spot |
| `reminders done`       | `reminders` | Fails     | Any spot |
| `reminders remove`     | `reminders` | Fails     | Any spot |
| `reminders show`       | `reminders` | Fails     | Any spot |
| `screen sources`       | `screen`    | Works     | Any spot |
| `screen shot`          | `screen`    | Fails     | Any spot |
| `screen record start`  | `record`    | Fails     | Any spot |
| `screen record stop`   | `record`    | Fails     | Any spot |
| `screen record status` | `record`    | Works     | Any spot |
| `apps list`            | None        | Works     | Any spot |
| `apps quit`            | `apps`      | Fails     | Any spot |
| `window frame`         | `windows`   | Works     | Any spot |
| `window move`          | `windows`   | Fails     | Any spot |
| `window list`          | `windows`   | Works     | Any spot |
| `color pick`           | None        | Fails     | Any spot |
| `power lid-closed`     | `power`     | Fails     | Any spot |
| `power readings`       | None        | Works     | Any spot |
| `bluetooth devices`    | `bluetooth` | Works     | Any spot |
| `bluetooth read`       | `bluetooth` | Works     | Any spot |
| `bluetooth write`      | `bluetooth` | Fails     | Any spot |
| `display list`         | `display`   | Works     | Any spot |
| `display off`          | `display`   | Fails     | Any spot |
| `display on`           | `display`   | Fails     | Any spot |
| `emoji list`           | None        | Works     | Any spot |
| `symbols list`         | None        | Works     | Any spot |
| `date read`            | None        | Works     | Any spot |
| `translate text`       | None        | Works     | Any spot |
| `translate languages`  | None        | Works     | Any spot |
| `image text`           | None        | Works     | Any spot |
| `image codes`          | None        | Works     | Any spot |
| `link read`            | `network`   | Works     | Any spot |

<details>
<summary><code>access list</code> — Lists each permission and its state.</summary>

## access list

`openspot access list`

It prints an `item=<id>` record for each macOS permission that a spot can need, then `app=`, `path=` and `access=` for
each app that Openspot reads.

- The permissions are `accessibility`, `automation`, `screen`, `calendars`, `reminders`, `camera`, `microphone`,
  `input`, `bluetooth` and `helper`.
- Each has its `title=`, its `access=`, the `spots=` that are on and need it for a call they make, and as `maybe=` the
  spots that need it only for some forms of a call.
- `access=` is `allowed`, `denied`, `unasked`, or `unknown`, as for an app that is closed.
- The record of the selected text has `app=accessibility`.

</details>

<details>
<summary><code>access ask</code> — Asks macOS for a permission.</summary>

## access ask

`openspot access ask <app|accessibility>`

The permission is Openspot's for the app, or for Accessibility. It asks only when people haven't chosen yet, and prints
the permission's record.

</details>

<details>
<summary><code>access grant</code> — Walks people through each missing permission.</summary>

## access grant

`openspot access grant [id] [--next] [--end]`

It opens the ask in the panel, one permission at a time, or only the one you name, such as `screen`.

- With no id, it prints the guided grant that runs, or nothing when none runs.
- `--next` takes the step the ask waits on: it asks macOS, which shows its own question or its switch in System
  Settings. A step that needs a restart, such as `screen`, restarts Openspot on the next `--next`.
- `--end` ends it.
- The print is an `item=grant` block with `spot=`, `title=`, the `ask=` title that says what the step does for people,
  the `message=` line that says what to allow or turn on, the `step=` it waits on and the `allow=` words of its main
  button.

</details>

<details>
<summary><code>calendar events</code> — Lists the events that haven't ended.</summary>

## calendar events

`openspot calendar events [--days <n>] [--all] [--hide <id>]...`

Each event is an item. [Calendar and Reminders](calendar-and-reminders.md) lists its keys.

- `--days` counts from today, which is day 1, the default.
- `--hide` leaves out the events of a calendar, by its id. Repeat it for each one. An id of a list of reminders does
  nothing here, so a script can pass one set of hidden ids to `calendar events` and `reminders due`.
- It leaves out each calendar that [`calendar calendars`](#calendar-calendars) marks `hidden=true`, and `--all` keeps them.

</details>

<details>
<summary><code>calendar calendars</code> — Lists each calendar.</summary>

## calendar calendars

`openspot calendar calendars`

Each is an item with its `title`, its account as the `detail`, and its `color`.

- A calendar that people unticked in Calendar has `hidden=true`. When they unticked none, so has each calendar they
  subscribe to, the calendar of birthdays, and each calendar they can't change, such as a room's or a colleague's.

</details>

<details>
<summary><code>calendar add</code> — Adds an event from words.</summary>

## calendar add

`openspot calendar add [--dry-run] <words>...`

The words are such as `Lunch tomorrow 13:00`. The event goes to the default calendar, and the command prints its item.
[Calendar and Reminders](calendar-and-reminders.md) says how it reads the words. `--dry-run` prints the item and adds
nothing.

</details>

<details>
<summary><code>calendar show</code> — Opens Calendar on the day of an event.</summary>

## calendar show

`openspot calendar show <id>`

</details>

<details>
<summary><code>reminders due</code> — Lists late, due and done reminders.</summary>

## reminders due

`openspot reminders due [--days <n>] [--hide <id>]...`

Each is an item: the open reminders that are late or due through the end of day `n`, and each one done today.
[Calendar and Reminders](calendar-and-reminders.md) lists its keys. `--days` and `--hide` work as in `calendar events`,
with the id of a list.

</details>

<details>
<summary><code>reminders lists</code> — Lists each list of reminders.</summary>

## reminders lists

`openspot reminders lists`

Each is an item with its `title`, its account as the `detail`, and its `color`.

</details>

<details>
<summary><code>reminders in</code> — Lists the open reminders of a list.</summary>

## reminders in

`openspot reminders in <list>`

`<list>` is its id or its title. Those with a date come first, by their time.

</details>

<details>
<summary><code>reminders add</code> — Adds a reminder from words.</summary>

## reminders add

`openspot reminders add [--dry-run] [--url <link>] [--notes <text>] [--at <time>] [--list <list>] [--no-alert] <words>...`

The words are such as `Call mom tomorrow 9am`. The reminder goes to the default list, and the command prints its item.
[Calendar and Reminders](calendar-and-reminders.md) says how it reads the words.

| Flag               | Does                                                                                                                                   |
| ------------------ | -------------------------------------------------------------------------------------------------------------------------------------- |
| `--at`             | Takes a time, such as `tomorrow 8:00` or `2026-11-11T08:00:00+01:00`, or `none` for no date. The words are then the title as they are. |
| `--list`           | Names a list by its id or its title, and makes it when no list has that title.                                                         |
| `--url`, `--notes` | Fill those fields.                                                                                                                     |
| `--no-alert`       | Sets no alert, so the reminder waits in its list without a sound.                                                                      |
| `--dry-run`        | Prints the item and adds nothing.                                                                                                      |

</details>

<details>
<summary><code>reminders move</code> — Moves a reminder to a new time.</summary>

## reminders move

`openspot reminders move <id> [--dry-run] [--no-alert] <words>...`

The words name the time, such as `in 1 hour` or `tomorrow 9:00`, and the command prints the item. A day with no time
makes it a reminder of the whole day. `--no-alert` sets no alert at the new time, and `--dry-run` moves nothing.

</details>

<details>
<summary><code>reminders done</code> — Ticks a reminder, or opens it again.</summary>

## reminders done

`openspot reminders done <id> [true|false]`

`false` opens it again. It prints nothing.

</details>

<details>
<summary><code>reminders remove</code> — Deletes a reminder.</summary>

## reminders remove

`openspot reminders remove <id>`

</details>

<details>
<summary><code>reminders show</code> — Opens Reminders on a reminder.</summary>

## reminders show

`openspot reminders show [<id>]`

With no id, it opens Reminders on its lists.

</details>

<details>
<summary><code>screen sources</code> — Lists each display, window, microphone and camera.</summary>

## screen sources

`openspot screen sources`

Each is an item, whose id is its [source](screen-capture.md#sources).

</details>

<details>
<summary><code>screen shot</code> — Takes a picture of the screen.</summary>

## screen shot

`openspot screen shot [source] [--cursor] [--format png|jpg|heic] [file | -]`

It prints the path of the picture. With `-`, it writes the picture to stdout, and fails on a terminal.
[Screen capture](screen-capture.md) has each source and format.

</details>

<details>
<summary><code>screen record start</code> — Starts a recording of the screen.</summary>

## screen record start

`openspot screen record start [source] [input]... [--cursor] [--events <file>] [file | -]`

It records to `.mp4` or `.mov`, or with `-` streams to stdout as fragmented MP4, and returns at once.
[Screen capture](screen-capture.md) has each source, input and flag.

</details>

<details>
<summary><code>screen record stop</code> — Ends the recording.</summary>

## screen record stop

`openspot screen record stop`

It prints the path of each file, the video first, and why a recording that ended by itself ended. A streamed video
prints no path.

</details>

<details>
<summary><code>screen record status</code> — Prints whether a recording runs.</summary>

## screen record status

`openspot screen record status`

It prints one block with `state=`, and `seconds=` unless it's `idle`:

- `recording`, with its files, or `stream=stdout` for a streamed video.
- `ended`, with the files of a recording that ended by itself, until you stop it.
- `idle`.

</details>

<details>
<summary><code>apps list</code> — Prints your open apps.</summary>

## apps list

`openspot apps list [--json] [app]`

Each open app that has an icon in the Dock, or the one you name, is a block: `item=` its bundle ID, `title=`, `pid=` and
`path=`. It leaves out Openspot, and prints nothing when the app you name isn't open.

</details>

<details>
<summary><code>apps quit</code> — Asks an app to quit.</summary>

## apps quit

`openspot apps quit <app>`

The app can still ask people to save, or stay open. The command doesn't wait for the app to end, and does nothing when
the app isn't open.

</details>

<details>
<summary><code>window frame</code> — Prints the frame of the front window.</summary>

## window frame

`openspot window frame`

It prints the window, then the usable area of its screen, as `x y width height` from the top left of the main screen.

</details>

<details>
<summary><code>window move</code> — Moves the front window to a frame.</summary>

## window move

`openspot window move frame...`

The frame is `x y width height`.

- `50%`, `1/2` or a number from 0 to 1 is a part of the area, and any other number is points.
- With more frames, it moves to the frame after the one it holds now.

</details>

<details>
<summary><code>window list</code> — Lists the open windows of your apps.</summary>

## window list

`openspot window list [--json] [app]`

Each open window of the app, or of every app, is a block: `item=` its id, `app=` the app's bundle ID, `title=` and
`state=`.

- `state` is `shown`, `minimized`, `hidden` with its app, or `elsewhere`, on another Space.
- A window `elsewhere` has no `title=`. A few of these are leftovers of a window that closed, which macOS drops later.
- It fails while the screen is locked, or when it can't read an app's windows. So nothing printed, with code 0, means
  that no window is open.
- It leaves out menus, tooltips, sheets and floating panels, and the windows of Openspot and of apps with no icon in the
  Dock.

</details>

<details>
<summary><code>color pick</code> — Prints the colour people pick.</summary>

## color pick

`openspot color pick`

</details>

<details>
<summary><code>power lid-closed</code> — Keeps the Mac awake with its lid closed.</summary>

## power lid-closed

`openspot power lid-closed`

It holds while the call runs, and prints `on` once it does. The screen can still sleep and lock.

</details>

<details>
<summary><code>power readings</code> — Prints one sample of the chip's power.</summary>

## power readings

`openspot power readings [--json]`

The block has `watts`, `cpu-watts`, `gpu-watts`, `ane-watts` and `thermal-pressure`.

</details>

<details>
<summary><code>bluetooth devices</code> — Lists the Bluetooth LE devices in reach.</summary>

## bluetooth devices

`openspot bluetooth devices [--service <uuid>]... [--for <seconds>] [--json]`

Each device is a block: `item=` its id, `title=` its name and `signal=` in dBm.

- `--for` is how many seconds it looks, 3 by default and 30 at most.
- `--service` keeps only the devices that advertise a service, such as `932C32BD-0000-47A2-835A-A8D455B859DD`.
- A device that is linked to another app or phone may not advertise.

</details>

<details>
<summary><code>bluetooth read</code> — Reads values of Bluetooth LE devices.</summary>

## bluetooth read

`openspot bluetooth read [--json] <devices> <characteristic>...`

`<devices>` is the id of one device, or several split by commas, which Openspot reaches at the same time. A
characteristic is its UUID, or its short form of 4 or 8 hex digits, such as `2A19`. The command prints a block for each
value, as hex with two digits for each byte:

```text
item=867F4A51-4291-28FF-1E13-7417F6DBC2E8/932C32BD-0002-47A2-835A-A8D455B859DD
device=867F4A51-4291-28FF-1E13-7417F6DBC2E8
characteristic=932C32BD-0002-47A2-835A-A8D455B859DD
value=01
```

- A value it can't read or write has `failure=` with the reason in place of `value=`. The call prints every block, then
  ends with code 1.
- The first call to a device takes a second or two. Openspot keeps the link for 30 seconds after the last call, and then
  lets it go, so another app or a phone can reach the device.
- Openspot answers one Bluetooth call at a time, so a long `bluetooth devices` holds the next.

</details>

<details>
<summary><code>bluetooth write</code> — Writes values to Bluetooth LE devices.</summary>

## bluetooth write

`openspot bluetooth write [--json] <devices> <characteristic>=<hex>...`

It takes the devices and prints the blocks as `bluetooth read` does, and waits until each device confirms. Here, Lamp
turns a lamp on:

```toml
title = "Lamp"
icon = "lightbulb"

[uses]
bluetooth = "Turns the lamp on."
```

```sh
#!/bin/sh
lamp=867F4A51-4291-28FF-1E13-7417F6DBC2E8
power=932C32BD-0002-47A2-835A-A8D455B859DD
case "$1" in
  show) openspot bluetooth read "$lamp" "$power" | grep -q '^value=01$' && state=On || state=Off
        printf 'item=lamp\ntitle=%s\n' "$state" ;;
  press) openspot bluetooth write "$lamp" "$power=01" ;;
esac
```

- It waits 3 seconds for a device, then links again and tries once more.
- A characteristic that takes only writes with no answer is written with no wait.
- [Act when the Mac sleeps](../react/mac-events.md#act-when-the-mac-sleeps-or-a-display-changes) turns a lamp off with
  the Mac.

</details>

<details>
<summary><code>display list</code> — Lists the displays.</summary>

## display list

`openspot display list [--json]`

Each display is a block: `item=` its id, `title=` its name and `state=on` or `state=off`. A display that Openspot turned
off stays in the list, also after a quit.

</details>

<details>
<summary><code>display off</code> — Turns a display off.</summary>

## display off

`openspot display off <id>`

The display is then as if its cable were out: its windows move to another display, and macOS no longer lists it. Here,
Displays turns off the one you pick:

```toml
title = "Displays"
icon = "display.2"

[uses]
display = "Turns the display you pick off."
```

```sh
#!/bin/sh
. "$OPENSPOT_SH"
case "$1" in
  show) openspot display list | openspot_rows item title state | openspot_items ;;
  press) openspot display off "$(value openspot.item)" ;;
esac
```

- The last display that is on stays on, so the call fails.
- Openspot turns each such display on again when it quits. A logout or a restart of the Mac does too.
- When a display doesn't come back, take its cable out and put it in again.
- A display that goes dark or lights sends an
  [event](../react/mac-events.md#act-when-the-mac-sleeps-or-a-display-changes).

</details>

<details>
<summary><code>display on</code> — Turns on a display that Openspot turned off.</summary>

## display on

`openspot display on <id>`

</details>

<details>
<summary><code>emoji list</code> — Lists each emoji.</summary>

## emoji list

`openspot emoji list [--tone <name>]`

Each emoji is an item, with its name in the language of the Mac. One that takes a skin tone has `tones=`, its forms in
each tone from none to dark, split by spaces.

</details>

<details>
<summary><code>symbols list</code> — Lists each symbol of the Character Viewer.</summary>

## symbols list

`openspot symbols list`

</details>

<details>
<summary><code>date read</code> — Prints the date that words name.</summary>

## date read

`openspot date read [--morning <h:mm>] [--evening <h:mm>] [--later <hours>] [--weekend saturday|sunday] [words...]`

It reads words such as `25 dec`, `2h`, `251226`, `later`, `the weekend`, `3 days ago` or `morgen 15:00`, and prints
`item`, `time` and `at` in ISO 8601. `item` is `yyyy-MM-dd`, with `HH:mm` in the zone of the Mac when the words name a
time.

| Flag        | Sets                                                                      |
| ----------- | ------------------------------------------------------------------------- |
| `--morning` | The time of the morning, which a day with no time takes: 8:00 by default. |
| `--evening` | The time of the evening: 19:00 by default.                                |
| `--later`   | How many hours `later` waits: 3 by default.                               |
| `--weekend` | The day the weekend starts: `saturday` by default.                        |

- A length of hours, minutes and seconds, such as `90s`, `1h 30m` or `half an hour`, also prints its `seconds`.
- Six or eight digits are a date in the order of the region.
- With no words, it reads each line of stdin and prints a block for each, with `words=`.
- It prints nothing when the words are more than a date.

</details>

<details>
<summary><code>translate text</code> — Translates the text on stdin.</summary>

## translate text

`openspot translate text [--from <code>] [--to <code>]`

When it can't translate, it prints one of these:

- `status=unknown`: it can't tell the language of the text.
- `status=missing`: macOS hasn't downloaded a language.
- `status=unsupported`: it knows no way between the two languages.
- `status=failed`: any other fault.

</details>

<details>
<summary><code>translate languages</code> — Lists the languages that <code>translate text</code> knows.</summary>

## translate languages

`openspot translate languages`

On macOS 15, this and `translate text` fail, since translation needs macOS 26 or later.

</details>

<details>
<summary><code>image text</code> — Prints the text in a picture.</summary>

## image text

`openspot image text [file | -]`

It reads a PNG, JPEG, HEIC or TIFF from the file, or from stdin with `-` or no file, and prints a line for each line it
finds. So `openspot screen shot - | openspot image text` reads the text on the screen.

- It prints nothing when stdin is empty, and fails when what it reads is no picture.
- The first read after you install or update Openspot can take up to a minute, while macOS prepares its text model. Show
  that your spot is working, such as with a `Reading…` detail.

</details>

<details>
<summary><code>image codes</code> — Prints the codes and barcodes in a picture.</summary>

## image codes

`openspot image codes [file | -]`

Each QR code and barcode is a block, with its `code=` and its `kind=`, such as `qr`. It reads the picture as
`image text` does.

</details>

<details>
<summary><code>link read</code> — Prints the title and icon of each link.</summary>

## link read

`openspot link read [--cached] [--wait <seconds>] <url>...`

Each link is a block, in the order you give them: its `url=`, its `title=`, the name of its `site=`, the `description=` its
page gives of itself, and the path of a PNG of its site's `icon=`. It leaves out each line it doesn't find.

```text
openspot link read https://www.youtube.com/watch?v=dQw4w9WgXcQ
```

- `url=` is the link you gave, also when its site redirects.
- Openspot keeps what it reads, so a link it has read answers at once. It may remove a kept icon to make room; to keep
  one for good, copy the file into your spot's data.
- A link of a known service has its [logo](logos.md), such as `icon=logo:github`, in place of a file, and
  the service's name as its `site=`.
- `--cached` answers only from what it kept and asks the network nothing, so it prints `url=`, and the site's icon when
  it's a logo or it has read the site before. Use it for a list that shows many links.
- `--wait` is the most seconds it reads each link, its icon included, 10 by default.
- When it can't read a page, it still prints that link's `url=`, and its site's icon when it finds one, says why, and
  ends with code 1. It keeps nothing of that page, so the next read asks again.

</details>
