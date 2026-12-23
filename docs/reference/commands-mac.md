# The Mac

These commands reach the Mac's permissions, calendars, reminders, screen, windows, power, Bluetooth and displays, and read pictures and links:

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
| `translate` | Translates text.                              |
| `image`     | Reads text and codes in a picture.            |
| `link`      | Reads the title and icon of a link.           |

<details>
<summary><code>access list</code> — Lists each permission and its state.</summary>

## access list

`openspot access list`

Needs `context`. Works in a read. Any spot can run it.

Prints an `item=<id>` record for each macOS permission that a spot can need, then `app=`, `path=` and `access=` for
each app that Openspot reads.

- The permissions are `accessibility`, `automation`, `screen`, `calendars`, `reminders`, `camera`, `microphone`,
  `input`, `bluetooth` and `helper`.
- Each has its `title=`, its `access=`, the `spots=` that are on and need it for a call they make, and as `maybe=` the
  spots that need it only for some forms of a call.
- A permission is `allowed`, `denied`, `unasked`, or `unknown`, as for an app that is closed.
- The record of the selected text has `app=accessibility`.

</details>

<details>
<summary><code>access ask</code> — Asks macOS for a permission.</summary>

## access ask

`openspot access ask <app|accessibility>`

Needs `context`. Fails in a read. Any spot can run it.

Asks macOS for Openspot's permission for the app, or to Accessibility, when people have not chosen yet, and prints its
record.

</details>

<details>
<summary><code>access grant</code> — Walks people through each missing permission.</summary>

## access grant

`openspot access grant [id] [--next] [--end]`

Needs `spots`. Works in a read. Any spot can run it.

Opens the ask in the panel, which walks people through each macOS permission that a spot lacks, one at a time.

- With a permission, such as `screen`, it walks them through that one.
- `--next` takes the step the ask waits on: it asks macOS, which shows its own question or its switch in System
  Settings. A step that needs a restart, such as `screen`, restarts Openspot on the next `--next`.
- With no id, it prints the guided grant that runs, or nothing when none runs. `--end` ends it.
- That print is an `item=grant` block with `spot=`, `title=`, the `ask=` title that says what the step it waits on does for
  people, the `message=` line under it that says what to allow or turn on, the `step=` it waits on and the `allow=` words of its main button.

</details>

<details>
<summary><code>calendar events</code> — Lists the events that have not ended.</summary>

## calendar events

`openspot calendar events [--days n] [--all] [--hide id]...`

Needs `calendar`. Works in a read. Any spot can run it.

Prints each event that has not ended through the end of day n as a row.

- [The calendar guide](calendar-and-reminders.md) has each flag and the fields of a row.

</details>

<details>
<summary><code>calendar calendars</code> — Lists each calendar.</summary>

## calendar calendars

`openspot calendar calendars`

Needs `calendar`. Works in a read. Any spot can run it.

Prints each calendar as a row.

</details>

<details>
<summary><code>calendar add</code> — Adds an event from words.</summary>

## calendar add

`openspot calendar add [--dry-run] <words>...`

Needs `calendar`. Fails in a read. Any spot can run it.

Adds an event from words such as `Lunch tomorrow 13:00`, and prints its row.

- With `--dry-run`, it prints the row, adds nothing and works in a read.

</details>

<details>
<summary><code>calendar show</code> — Opens Calendar on the day of an event.</summary>

## calendar show

`openspot calendar show <id>`

Needs `calendar`. Fails in a read. Any spot can run it.

Opens Calendar on the day of the event of a row.

</details>

<details>
<summary><code>reminders due</code> — Lists late, due and done reminders.</summary>

## reminders due

`openspot reminders due [--days n] [--hide id]...`

Needs `reminders`. Works in a read. Any spot can run it.

Prints each open reminder that is late or due through the end of day n, and each one done today, as a row.

</details>

<details>
<summary><code>reminders lists</code> — Lists each list of reminders.</summary>

## reminders lists

`openspot reminders lists`

Needs `reminders`. Works in a read. Any spot can run it.

Prints each list of reminders as a row.

</details>

<details>
<summary><code>reminders in</code> — Lists the open reminders of a list.</summary>

## reminders in

`openspot reminders in <list>`

Needs `reminders`. Works in a read. Any spot can run it.

Prints each open reminder of a list, named by its id or its title, as a row.

</details>

<details>
<summary><code>reminders add</code> — Adds a reminder from words.</summary>

## reminders add

`openspot reminders add [--dry-run] [--url link] [--notes text] [--at time] [--list list] [--no-alert] <words>...`

Needs `reminders`. Fails in a read. Any spot can run it.

Adds a reminder from words such as `Call mom tomorrow 9am`, and prints its row.

- With `--dry-run`, it prints the row, adds nothing and works in a read.

</details>

<details>
<summary><code>reminders move</code> — Moves a reminder to a new time.</summary>

## reminders move

`openspot reminders move <id> [--dry-run] [--no-alert] <words>...`

Needs `reminders`. Fails in a read. Any spot can run it.

Moves a reminder to the time of words such as `in 1 hour`, and prints its row.

- With `--dry-run`, it prints the row, moves nothing and works in a read.

</details>

<details>
<summary><code>reminders done</code> — Ticks a reminder, or opens it again.</summary>

## reminders done

`openspot reminders done <id> [true|false]`

Needs `reminders`. Fails in a read. Any spot can run it.

Ticks a reminder, or with `false` opens it again.

</details>

<details>
<summary><code>reminders remove</code> — Deletes a reminder.</summary>

## reminders remove

`openspot reminders remove <id>`

Needs `reminders`. Fails in a read. Any spot can run it.

Deletes a reminder.

</details>

<details>
<summary><code>reminders show</code> — Opens Reminders on a reminder.</summary>

## reminders show

`openspot reminders show [<id>]`

Needs `reminders`. Fails in a read. Any spot can run it.

Opens Reminders on the reminder of a row, or on its lists with no id.

</details>

<details>
<summary><code>screen sources</code> — Lists each display, window, microphone and camera.</summary>

## screen sources

`openspot screen sources`

Needs `screen`. Works in a read. Any spot can run it.

Prints each display, window, microphone and camera as a row, with its source as the id.

- [The screen guide](screen-capture.md) has each source, input and flag of `screen`.

</details>

<details>
<summary><code>screen shot</code> — Takes a picture of the screen.</summary>

## screen shot

`openspot screen shot [source] [--cursor] [--format png|jpg|heic] [file | -]`

Needs `screen`. Fails in a read. Any spot can run it.

Takes a picture and prints its path. With `-`, it writes the picture to stdout and fails on a terminal.

</details>

<details>
<summary><code>screen record start</code> — Starts a recording of the screen.</summary>

## screen record start

`openspot screen record start [source] [input]... [--cursor] [--events file] [file | -]`

Needs `record`. Fails in a read. Any spot can run it.

Starts a recording to `.mp4` or `.mov`, or with `-` streams it to stdout as fragmented MP4.

</details>

<details>
<summary><code>screen record stop</code> — Ends the recording.</summary>

## screen record stop

`openspot screen record stop`

Needs `record`. Fails in a read. Any spot can run it.

Ends the recording and prints each file, the video first. A streamed video prints no file.

</details>

<details>
<summary><code>screen record status</code> — Prints whether a recording runs.</summary>

## screen record status

`openspot screen record status`

Needs `record`. Works in a read. Any spot can run it.

Prints `state=recording` with its files, or `stream=stdout`, and seconds, or `state=idle`. A recording
that ended by itself prints `state=ended`, with its files, until you stop it.

</details>

<details>
<summary><code>apps list</code> — Prints your open apps.</summary>

## apps list

`openspot apps list [--json] [app]`

Needs no use. Works in a read. Any spot can run it.

Prints each open app that has an icon in the Dock, or the one you name, as a block: `item=` its bundle ID, `title=`,
`pid=` and `path=`.

- It leaves out Openspot, and prints nothing when the app you name isn't open.

</details>

<details>
<summary><code>apps quit</code> — Asks an app to quit.</summary>

## apps quit

`openspot apps quit <app>`

Needs `apps`. Fails in a read. Any spot can run it.

Asks the app with that bundle ID to quit. The app can still ask people to save, or stay open.

- It doesn't wait for the app to end, and does nothing when the app isn't open.

</details>

<details>
<summary><code>window frame</code> — Prints the frame of the front window.</summary>

## window frame

`openspot window frame`

Needs `windows`. Works in a read. Any spot can run it.

Prints the front window, then the usable area of its screen, as `x y width height` from the top left of the main
screen.

</details>

<details>
<summary><code>window move</code> — Moves the front window to a frame.</summary>

## window move

`openspot window move frame...`

Needs `windows`. Fails in a read. Any spot can run it.

Moves the front window to a frame, `x y width height`.

- `50%`, `1/2` or a number from 0 to 1 is a part of the area, and any other number is points.
- With more frames, it moves to the frame after the one it holds now.

</details>

<details>
<summary><code>window list</code> — Lists the open windows of your apps.</summary>

## window list

`openspot window list [--json] [app]`

Needs `windows`. Works in a read. Any spot can run it.

Prints each open window of the app, or of every app, as a block: `item=` its id, `app=` the app's bundle ID, `title=`
and `state=`.

- `state` is `shown`, `minimized`, `hidden` with its app, or `elsewhere`, on another Space.
- A window `elsewhere` has no `title=`. A few of these are leftovers of a window that closed, which macOS drops later.
- It prints nothing when the app has no open window, or isn't open.
- It fails while the screen is locked, or when it can't read an app's windows. So nothing printed, with code 0, means
  that no window is open.
- It leaves out menus, tooltips, sheets and floating panels, and the windows of Openspot and of apps with no icon in the
  Dock.

</details>

<details>
<summary><code>color pick</code> — Prints the colour people pick.</summary>

## color pick

`openspot color pick`

Needs `color`. Fails in a read. Any spot can run it.

Prints the colour people pick on the screen.

</details>

<details>
<summary><code>power lid-closed</code> — Keeps the Mac awake with its lid closed.</summary>

## power lid-closed

`openspot power lid-closed`

Needs `power`. Fails in a read. Any spot can run it.

Keeps the Mac awake with its lid closed while the call runs, and prints `on` once it holds.

- The screen can still sleep and lock.

</details>

<details>
<summary><code>power readings</code> — Prints one sample of the chip's power.</summary>

## power readings

`openspot power readings [--json]`

Needs no use. Works in a read. Any spot can run it.

Prints one sample of the power of the chip as one block: `watts`, `cpu-watts`, `gpu-watts`, `ane-watts` and
`thermal-pressure`.

</details>

<details>
<summary><code>bluetooth devices</code> — Lists the Bluetooth LE devices in reach.</summary>

## bluetooth devices

`openspot bluetooth devices [--service <uuid>]... [--for <seconds>] [--json]`

Needs `bluetooth`. Works in a read. Any spot can run it.

Prints each device in reach: `item=` its id, `title=` its name and `signal=` in dBm. [Bluetooth](bluetooth.md) has
the rest.

</details>

<details>
<summary><code>bluetooth read</code> — Reads values of Bluetooth LE devices.</summary>

## bluetooth read

`openspot bluetooth read [--json] <devices> <characteristic>...`

Needs `bluetooth`. Works in a read. Any spot can run it.

Prints the value of each characteristic of each device as hex.

</details>

<details>
<summary><code>bluetooth write</code> — Writes values to Bluetooth LE devices.</summary>

## bluetooth write

`openspot bluetooth write [--json] <devices> <characteristic>=<hex>...`

Needs `bluetooth`. Fails in a read. Any spot can run it.

Writes the bytes, and waits until the device confirms each write that it confirms.

</details>

<details>
<summary><code>display list</code> — Lists the displays.</summary>

## display list

`openspot display list [--json]`

Needs `display`. Works in a read. Any spot can run it.

Prints each display: `item=` its id, `title=` its name and `state=on` or `state=off`. [Displays](display.md) has the
rest.

</details>

<details>
<summary><code>display off</code> — Turns a display off.</summary>

## display off

`openspot display off <id>`

Needs `display`. Fails in a read. Any spot can run it.

Turns a display off, as if its cable were out. The last display that is on stays on.

</details>

<details>
<summary><code>display on</code> — Turns on a display that Openspot turned off.</summary>

## display on

`openspot display on <id>`

Needs `display`. Fails in a read. Any spot can run it.

Turns on a display that Openspot turned off.

</details>

<details>
<summary><code>emoji list</code> — Lists each emoji.</summary>

## emoji list

`openspot emoji list [--tone name]`

Needs no use. Works in a read. Any spot can run it.

Prints each emoji as an item, with its name in the language of the Mac.

- An emoji that takes a skin tone has `tones=`, its forms in each tone from none to dark, split by spaces.

</details>

<details>
<summary><code>symbols list</code> — Lists each symbol of the Character Viewer.</summary>

## symbols list

`openspot symbols list`

Needs no use. Works in a read. Any spot can run it.

Prints each symbol of the Character Viewer as an item.

</details>

<details>
<summary><code>translate text</code> — Translates the text on stdin.</summary>

## translate text

`openspot translate text [--from code] [--to code]`

Needs no use. Works in a read. Any spot can run it.

Translates the text on stdin.

- It prints `status=unknown` when it can't tell the language of the text, `status=missing` when macOS hasn't
  downloaded a language, `status=unsupported` when it knows no way between the two, and `status=failed` for any other
  fault.

</details>

<details>
<summary><code>translate languages</code> — Lists the languages it translates.</summary>

## translate languages

`openspot translate languages`

Needs no use. Works in a read. Any spot can run it.

Prints the languages that `translate text` knows.

</details>

<details>
<summary><code>image text</code> — Prints the text in a picture.</summary>

## image text

`openspot image text [file | -]`

Needs no use. Works in a read. Any spot can run it.

Prints the text in a picture, one line for each line it finds. It reads a PNG, JPEG, HEIC or TIFF from the file, or
from stdin with `-` or no file, so `openspot screen shot - | openspot image text` reads the text on the screen.

- It prints nothing when stdin is empty, and fails when what it reads is no picture.
- The first read after you install or update Openspot can take up to a minute, while macOS prepares its text model.
  Show that your spot is working, such as with a `Reading…` detail.

</details>

<details>
<summary><code>image codes</code> — Prints the codes and barcodes in a picture.</summary>

## image codes

`openspot image codes [file | -]`

Needs no use. Works in a read. Any spot can run it.

Prints a block for each QR code and barcode in a picture, with its `code=` and its `kind=`, such as `qr`.
It reads the picture as `image text` does.

</details>

<details>
<summary><code>link read</code> — Prints the title and icon of each link.</summary>

## link read

`openspot link read [--cached] [--wait seconds] <url>...`

Needs `network`. Works in a read. Any spot can run it.

Prints a block for each link, in the order you give them: its `url=`, its `title=`, and the path of a PNG of its site's
`icon=`. It reads the page as Messages reads a link, and leaves out each line it doesn't find.

```text
openspot link read https://www.youtube.com/watch?v=dQw4w9WgXcQ
```

- `url=` is the link you gave, also when its site redirects.
- Openspot keeps what it reads. A link it has read answers at once, and each page of a site shares the site's icon.
- A link of a known service has its [logo](logos.md), such as `icon=logo:github`, in place of a file.
- With `--cached` it answers only from what it kept and asks the network nothing, so it prints `url=`, and the site's
  icon when it's a logo or it has read the site before. Use it for a list that shows many links.
- `--wait` is the most seconds it waits for each page, 10 unless you give it.
- Openspot may remove a kept icon to make room. To keep one for good, copy the file into your spot's data.
- When it can't reach a site, it still prints that link's `url=`, says why, and ends with code 1.

</details>
