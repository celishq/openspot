# The Mac

These commands reach the Mac's permissions, calendars, reminders, screen, windows and power, and read pictures and links:

```sh
openspot calendar events --days 2
openspot reminders due
openspot screen shot
```

| Command | What it does |
| --- | --- |
| [`access list`](#access-list) | Lists each permission and its state. |
| [`access ask`](#access-ask) | Asks macOS for a permission. |
| [`access grant`](#access-grant) | Walks people through each missing permission. |
| [`calendar events`](#calendar-events) | Lists the events that have not ended. |
| [`calendar calendars`](#calendar-calendars) | Lists each calendar. |
| [`calendar add`](#calendar-add) | Adds an event from words. |
| [`calendar show`](#calendar-show) | Opens Calendar on the day of an event. |
| [`reminders due`](#reminders-due) | Lists late, due and done reminders. |
| [`reminders lists`](#reminders-lists) | Lists each list of reminders. |
| [`reminders in`](#reminders-in) | Lists the open reminders of a list. |
| [`reminders add`](#reminders-add) | Adds a reminder from words. |
| [`reminders move`](#reminders-move) | Moves a reminder to a new time. |
| [`reminders done`](#reminders-done) | Ticks a reminder, or opens it again. |
| [`reminders remove`](#reminders-remove) | Deletes a reminder. |
| [`reminders show`](#reminders-show) | Opens Reminders on a reminder. |
| [`screen sources`](#screen-sources) | Lists each display, window, microphone and camera. |
| [`screen shot`](#screen-shot) | Takes a picture of the screen. |
| [`screen record start`](#screen-record-start) | Starts a recording of the screen. |
| [`screen record stop`](#screen-record-stop) | Ends the recording. |
| [`screen record status`](#screen-record-status) | Prints whether a recording runs. |
| [`window frame`](#window-frame) | Prints the frame of the front window. |
| [`window move`](#window-move) | Moves the front window to a frame. |
| [`color pick`](#color-pick) | Prints the colour people pick. |
| [`power lid-closed`](#power-lid-closed) | Keeps the Mac awake with its lid closed. |
| [`power readings`](#power-readings) | Prints one sample of the chip's power. |
| [`emoji list`](#emoji-list) | Lists each emoji. |
| [`symbols list`](#symbols-list) | Lists each symbol of the Character Viewer. |
| [`translate text`](#translate-text) | Translates the text on stdin. |
| [`translate languages`](#translate-languages) | Lists the languages it translates. |
| [`image text`](#image-text) | Prints the text in a picture. |
| [`image codes`](#image-codes) | Prints the codes and barcodes in a picture. |
| [`link read`](#link-read) | Prints the title and icon of each link. |

## access list

`openspot access list`

Prints an `item=<id>` record for each macOS permission that a spot can need, then `app=`, `path=` and `access=` for
each app that Openspot reads. Needs `context`.

<details>
<summary>Details</summary>

- The permissions are `accessibility`, `automation`, `screen`, `calendars`, `reminders`, `camera`, `microphone`,
  `input` and `helper`.
- Each has its `title=`, its `access=`, the `spots=` that are on and need it for a call they make, and as `maybe=` the
  spots that need it only for some forms of a call.
- A permission is `allowed`, `denied`, `unasked`, or `unknown`, as for an app that is closed.
- The record of the selected text has `app=accessibility`.

</details>

## access ask

`openspot access ask <app|accessibility>`

Asks macOS for Openspot's permission for the app, or to Accessibility, when people have not chosen yet, and prints its
record. Needs `context`. Fails in a read.

## access grant

`openspot access grant [id] [--next] [--end]`

Opens the ask in the panel, which walks people through each macOS permission that a spot lacks, one at a time. Needs
`spots`.

<details>
<summary>Details</summary>

- With a permission, such as `screen`, it walks them through that one.
- `--next` takes the step the ask waits on: it asks macOS, which shows its own question or its switch in System
  Settings, or restarts Openspot for a step that needs it.
- With no id, it prints the guided grant that runs, or nothing when none runs. `--end` ends it.
- That print is an `item=grant` block with `spot=`, `title=`, the `ask=` that says what the spot would like to do, the
  `step=` it waits on and the `allow=` words of its main button.
- Then it prints an `item=<access>` block for each step, with `title=`, the `icon=` and `color=` it has in Settings,
  `state=` (`done`, `now` or `next`), the `place=` of its switch in System Settings, `how=`, the line that says where
  to turn it on when it turns on only there, and `why=` the spot needs it.

</details>

## calendar events

`openspot calendar events [--days n] [--all] [--hide id]...`

Prints each event that has not ended through the end of day n as a row. Needs `calendar`.

- [The calendar guide](../../app/Help/calendar.md) has each flag and the fields of a row.

## calendar calendars

`openspot calendar calendars`

Prints each calendar as a row. Needs `calendar`.

## calendar add

`openspot calendar add [--dry-run] <words>...`

Adds an event from words such as `Lunch tomorrow 13:00`, and prints its row. Needs `calendar`. Fails in a read.

- With `--dry-run`, it prints the row, adds nothing and works in a read.

## calendar show

`openspot calendar show <id>`

Opens Calendar on the day of the event of a row. Needs `calendar`. Fails in a read.

## reminders due

`openspot reminders due [--days n] [--hide id]...`

Prints each open reminder that is late or due through the end of day n, and each one done today, as a row. Needs
`reminders`.

## reminders lists

`openspot reminders lists`

Prints each list of reminders as a row. Needs `reminders`.

## reminders in

`openspot reminders in <list>`

Prints each open reminder of a list, named by its id or its title, as a row. Needs `reminders`.

## reminders add

`openspot reminders add [--dry-run] [--url link] [--notes text] [--at time] [--list list] [--no-alert] <words>...`

Adds a reminder from words such as `Call mom tomorrow 9am`, and prints its row. Needs `reminders`. Fails in a read.

- With `--dry-run`, it prints the row, adds nothing and works in a read.

## reminders move

`openspot reminders move <id> [--dry-run] [--no-alert] <words>...`

Moves a reminder to the time of words such as `in 1 hour`, and prints its row. Needs `reminders`. Fails in a read.

## reminders done

`openspot reminders done <id> [true|false]`

Ticks a reminder, or with `false` opens it again. Needs `reminders`. Fails in a read.

## reminders remove

`openspot reminders remove <id>`

Deletes a reminder. Needs `reminders`. Fails in a read.

## reminders show

`openspot reminders show [<id>]`

Opens Reminders on the reminder of a row, or on its lists with no id. Needs `reminders`. Fails in a read.

## screen sources

`openspot screen sources`

Prints each display, window, microphone and camera as a row, with its source as the id. Needs `screen`.

- [The screen guide](../../app/Help/screen.md) has each source, input and flag of `screen`.

## screen shot

`openspot screen shot [source] [--cursor] [--format png|jpg|heic] [file | -]`

Takes a picture and prints its path. With `-`, it writes the picture to stdout and fails on a terminal. Needs `screen`.
Fails in a read.

## screen record start

`openspot screen record start [source] [input]... [--cursor] [--events file] [file | -]`

Starts a recording to `.mp4` or `.mov`, or with `-` streams it to stdout as fragmented MP4. Needs `screen`. Fails in a read.

## screen record stop

`openspot screen record stop`

Ends the recording and prints each file, the video first. A streamed video prints no file. Needs `screen`. Fails in a read.

## screen record status

`openspot screen record status`

Prints `state=recording` with its files, or `stream=stdout`, and seconds, or `state=idle`. Needs `screen`.

## window frame

`openspot window frame`

Prints the front window, then the usable area of its screen, as `x y width height` from the top left of the main
screen. Needs `windows`.

## window move

`openspot window move frame...`

Moves the front window to a frame, `x y width height`. Needs `windows`. Fails in a read.

- `50%`, `1/2` or a number from 0 to 1 is a part of the area, and any other number is points.
- With more frames, it moves to the frame after the one it holds now.

## color pick

`openspot color pick`

Prints the colour people pick on the screen. Needs `color`. Fails in a read.

## power lid-closed

`openspot power lid-closed`

Keeps the Mac awake with its lid closed while the call runs, and prints `on` once it holds. Needs `power`. Fails in a
read.

- The screen can still sleep and lock.

## power readings

`openspot power readings [--json]`

Prints one sample of the power of the chip as one block: `watts`, `cpu-watts`, `gpu-watts`, `ane-watts` and
`thermal-pressure`.

## emoji list

`openspot emoji list [--tone name]`

Prints each emoji as an item, with its name in the language of the Mac.

- An emoji that takes a skin tone has `tones=`, its forms in each tone from none to dark, split by spaces.

## symbols list

`openspot symbols list`

Prints each symbol of the Character Viewer as an item.

## translate text

`openspot translate text [--from code] [--to code]`

Translates the text on stdin.

- It prints `status=unknown` when it can't tell the language of the text, `status=missing` when macOS hasn't
  downloaded a language, `status=unsupported` when it knows no way between the two, and `status=failed` for any other
  fault.

## translate languages

`openspot translate languages`

Prints the languages that `translate text` knows.

## image text

`openspot image text [file | -]`

Prints the text in a picture, one line for each line it finds. It reads a PNG, JPEG, HEIC or TIFF from the file, or
from stdin with `-` or no file, so `openspot screen shot - | openspot image text` reads the text on the screen.

- It prints nothing when stdin is empty, and fails when what it reads is no picture.
- The first read after you install or update Openspot can take up to a minute, while macOS prepares its text model.
  Show that your spot is working, such as with a `Reading…` detail.

## image codes

`openspot image codes [file | -]`

Prints a block for each QR code and barcode in a picture, with its `code=` and its `kind=`, such as `qr`.
It reads the picture as `image text` does.

## link read

`openspot link read [--cached] [--wait seconds] <url>...`

Prints a block for each link, in the order you give them: its `url=`, its `title=`, and the path of a PNG of its site's
`icon=`. It reads the page as Messages reads a link, and leaves out each line it doesn't find. Needs `network`.

```text
openspot link read https://www.youtube.com/watch?v=dQw4w9WgXcQ
```

<details>
<summary>Details</summary>

- Openspot keeps what it reads. A link it has read answers at once, and each page of a site shares the site's icon.
- With `--cached` it answers only from what it kept and asks the network nothing, so it prints `url=`, and the site's
  icon when it has read the site before. Use it for a list that shows many links.
- `--wait` is the most seconds it waits for each page, 10 unless you give it.
- Openspot may remove a kept icon to make room. To keep one for good, copy the file into your spot's data.
- When it can't reach a site, it still prints that link's `url=`, says why, and ends with code 1.

</details>
