# What your script prints

Your script prints blocks of `key=value` lines on stdout, and Openspot draws them.

```ini
frame=
title=Ports
detail=2 listening

item=4120
title=:3000
detail=node
```

## Lines

How Openspot reads what you print.

| Rule                 | Is                                                                                  |
| -------------------- | ----------------------------------------------------------------------------------- |
| `key=value`          | One line. It splits at the first `=`.                                               |
| A blank line         | Ends a block.                                                                       |
| `\n` and `\\`        | A new line and a backslash inside a value. `esc` of the shell helper writes them.  |
| An empty value       | No value.                                                                           |
| The same key again   | One more value, such as each `value=` of a chart.                                   |
| `---`                | Ends a frame. Openspot draws each frame as it comes.                                |

The first frame replaces what shows, and so does a later one that starts with `frame=`. A later frame without it
changes only the blocks it prints: a known id changes only the keys it prints, and a new id joins the end.

A value that comes from data, such as a file name, must not add a line. Print it with `esc` or `openspot_kv` of the
[shell helper](#the-shell-helper), or make sure it holds no new line.

## How a run ends

`show` has 10 seconds to print its first block, or Openspot stops it. Other runs have no limit.

A run fails when it prints `error=`, exits with a code other than 0, or is a `show` that prints nothing but writes to
stderr. People see the `error` message, or else the last line your script wrote to stderr. When `show` prints nothing
and writes nothing to stderr, the sheet says Nothing here yet. The Timeline keeps each failure with the whole run, under
`spot:<id>` and `tag:failure`.

A program your script starts reads the script's stdin. Close it with `</dev/null`, as in `curl "$url" </dev/null`.

## The first block

A block that starts with `frame=` or `error=` holds the frame's own keys. It comes first, and it isn't drawn.

| Key          | Is                                                                                   |
| ------------ | ------------------------------------------------------------------------------------ |
| `frame`      | The route of the page the frame is for, empty for the first sheet.                   |
| `error`      | A failure, with its message. People see the message.                                 |
| `title`      | The title of the card, and of the open sheet's header while it shows this answer. |
| `detail`     | The line under the card's title, and under the sheet's title.                       |
| `icon`       | The icon of the sheet's header in place of the spot's, while the sheet shows this answer. While an action that prints it runs, the icon of the card and of the header, and it breathes. |
| `class`      | The classes of the whole sheet. With it, the frame has a layout.                     |
| `value`      | The id of the block that the card and the menu bar show, when there's more than one. |
| `active`     | `true` when your spot's thing is on, such as a timer that runs.                      |
| `recents`    | `false` keeps the order you print, instead of the rows pressed last first.           |
| `hotkeys`    | `true` presses each of the first nine rows with ⌘1 to ⌘9, which show while ⌘ is held, and keeps the order you print, so a number stays on its row. A row that hides `press` takes no number. |
| `progress`   | How much of the work is done, from 0 to 1.                                           |
| `wait`       | In a form, what Save says while the form is sent, such as Reading the page.          |
| `send`       | In a form, `true` sends it as soon as it opens, when no required field is empty.    |
| `type`       | `form`: the frame asks for values, and sends them back to the same word.             |
| `out.<name>` | A value that an action gives back.                                                   |

A script that fails can also print a line `link=<url>`, a page that helps people fix it.

## Kinds of block

A block's first line is its kind and its id, such as `item=4120`.

| Kind      | Is                                     | Its own keys                                                         |
| --------- | -------------------------------------- | -------------------------------------------------------------------- |
| `item`    | A row of the list. A press runs `press`. | See [Items](#items).                                                |
| `items`   | The list itself, in a frame with a layout. | none |
| `box`     | A box that lays out the blocks whose `parent` names it. | none                                                |
| `peek`    | The [peek](../show/peek.md) of the row its `parent` names, drawn from the blocks whose `parent` names it. | none |
| `text`    | Words.                                 | `value`, the value on a card.                                        |
| `number`  | One value, or the parts of one.        | `value`, or its parts split by commas, which a ring or a bar shows side by side and the words show as their sum; `max`, a full ring or bar, which parts don't need; `unit`, as in `84%`; `display`, words in place of the value, and none when it's empty; `type`, `ring`, `bar` or `list`, its parts as rows of their colour, title and value; `color`, the colour of each part, split by commas, as `#rrggbb` or `accent`, `good`, `warn` or `bad`, shades of the accent by default. |
| `series`  | Points over time, a bar each.          | `value`, points split by commas, `-` for a gap; `add`, points after the last; `keep`, the most it holds, 60 by default and 600 at most; `max`, `unit`, `display`. |
| `icon`    | An icon alone, in the middle of its room. | `value`, the icon.                                                   |
| `picture` | An image that fills its room. With a colour class, such as `text-accent`, it fits its room at its left, and an SVG paints each `currentColor` in that colour and keeps its other colours; any other image shows only its shape, in that colour. | `icon`, the image. |
| `button`  | A verb people press. A press runs the button's id. | `scope`, `item` or `spot` in the ⌘K menu; `shortcut`, such as `cmd+r`; `confirm`, words that ask for a second press; `wait`, what its row, its Save, or else the sheet's foot says while it waits, such as Reading the page; in a peek, `action`, an `openspot` command, once for each one it runs in order. |
| `field`   | A text people type.                    | `value`; `type`, `multiline`, `slider`, `search` or `hotkey`; `placeholder`; `required`; `readonly`; `min` and `max` of a slider, 0 and 100 by default; `recording`, while a `hotkey` records. |
| `switch`  | On or off.                             | `value`, `true` or `false`; `type`, `tick` for a round tick.         |
| `choice`  | A menu of the `option` blocks after it. With none yet, it spins. | `value`, the chosen id; `type`, `list`, `swatches` or `multiple`; `color`, one colour of `swatches`. |
| `option`  | One choice of a `choice`.              | `title`, its id by default; `icon`.                                  |
| `part`    | One part of the `number` before it, in place of its `value`. | `title`, its id by default; `value`; `display`, words in place of the value; `color`. |
| A view    | A block your SwiftUI file draws, named by the file, such as `week=`. | Any key; see [Draw your own view](../further/views.md). |

A `field`, `switch` or `choice` runs its id with its new value as `value`. A text field sends as people type, and a
slider as they drag. A `search` field searches the items, and its `placeholder`, such as `Search or type minutes`,
names what the sheet's field searches. A switch or a choice closes the panel only with `close=true`.

A button is a row of the ⌘K menu when it has a `scope`, sits inside the `items` block, or is in a frame with no
layout. Anywhere else, it draws where the layout puts it. `button=press` names Return, and its `title` shows in the
footer.

A button with `scope=spot` and `shortcut=cmd+n` makes a new item. While the search is empty, it is also the first row
of the sheet's list, selected, so Return runs it.

## A frame of each kind

The Playground opens each of these frames, so you can change it and see what it draws.

### `item`

```ini
frame=

item=4120
title=:3000
detail=node
icon=network

item=5432
title=:5432
detail=postgres
icon=cylinder
```

### `items`

```ini
frame=
class=gap-part
hotkeys=true

text=heading
title=Ports

items=list
class=grow

item=4120
parent=list
title=:3000
detail=node

item=5432
parent=list
title=:5432
detail=postgres
```

### `box`

```ini
frame=
class=gap-part

box=row
class=flex-row gap-part

text=left
parent=row
class=grow
title=Left

text=right
parent=row
class=grow
title=Right
```

### `peek`

```ini
frame=

item=note
title=Groceries
detail=4 things

peek=preview
parent=note

text=body
parent=preview
title=Milk, bread, eggs and tea
```

### `text`

```ini
frame=
class=gap-part

text=song
title=Night drive
detail=2:14 / 3:40
color=#ff9500
```

### `number`

```ini
frame=
class=gap-part

number=battery
title=Battery
value=68
max=100
unit=%
type=ring
```

```ini
frame=
class=gap-part

number=junk
title=Junk
value=24.3,8.1,3.4
unit=GB
type=ring
color=accent,warn,#8e8e93
```

```ini
frame=
class=gap-part

number=caches
type=list
unit=GB

part=xcode
title=Xcode builds
value=24.3
color=accent

part=npm
title=npm cache
value=3.4
color=warn
```

### `series`

```ini
frame=
class=gap-part

series=load
title=Load
value=3,5,4,8,6,-,7,9
unit=%
```

### `icon`

```ini
frame=
class=gap-part items-center

icon=weather
class=h-20
value=cloud.sun.fill
```

### `picture`

```ini
frame=
class=gap-part

picture=art
class=h-56
icon=/System/Library/Desktop Pictures/.thumbnails/Sequoia.heic
```

### `button`

```ini
frame=
class=flex-row gap-part

button=refresh
class=grow
title=Refresh
icon=arrow.clockwise
shortcut=cmd+r

button=clear
class=grow
title=Clear
confirm=Clear all?
```

### `field`

```ini
frame=
class=gap-part

field=name
title=Name
placeholder=Type a name

field=volume
title=Volume
type=slider
value=40
```

### `switch`

```ini
frame=
class=gap-part

switch=awake
title=Keep awake
value=true
```

### `choice`

```ini
frame=
class=gap-part

choice=quality
title=Quality
value=high

option=high
title=High quality

option=low
title=Low quality
```

### `option`

```ini
frame=
class=gap-part

choice=folder
class=h-32
type=list
value=documents

option=documents
title=Documents
icon=doc

option=downloads
title=Downloads
icon=arrow.down.circle
```

### `part`

```ini
frame=
class=gap-part

number=disk
title=Disk
type=bar
max=500
unit=GB

part=apps
title=Apps
value=120
color=accent

part=photos
title=Photos
value=60
color=good
```

## Keys of every block

| Key      | Is                                                                    |
| -------- | --------------------------------------------------------------------- |
| `title`  | The first line of its words.                                          |
| `detail` | The line under the title.                                             |
| `icon`   | An SF Symbol, an emoji, an image file or a web image.                 |
| `tone`   | `good`, `warn` or `bad`: the colour of its words, or a dot on an item's icon. |
| `color`  | Its own colour, as `#rrggbb` or `accent`, `good`, `warn` or `bad`. Its words, the ring of a tick and [`bg-current`](classes.md#fills-edges-and-corners) take it, and so does each block inside it that has none. A number draws it as a bar at its edge, and a choice of `swatches` takes one for each swatch. |
| `parent` | The id of the box or list it sits in.                                 |
| `class`  | Its [classes](classes.md).                                            |
| `grow`   | `true` takes the free height of its box.                              |
| `close`  | Whether a press that shows nothing closes the panel.                  |

## Items

| Key             | Is                                                                        |
| --------------- | ------------------------------------------------------------------------- |
| `title`         | The first line of the row, the id by default.                             |
| `detail`        | The line under the title.                                                 |
| `icon`, `tone`  | The icon of the row, and a dot of its colour.                             |
| `badge`         | An SF Symbol in the corner of the icon, such as the kind of the row.      |
| `value`         | `true` shows a checkmark.                                                 |
| `keywords`      | Words that find the row but don't show, split by commas.                  |
| `place`         | Where the row sits in your spot, which the panel's search shows.          |
| `pin`           | `top` or `bottom`: the edge the row stays at while the rest scroll.       |
| `hides`         | A button of the ⌘K menu the row doesn't offer, one line each.             |
| `icon.<button>` | The icon of that button in the row's ⌘K menu, such as `icon.copy=doc.on.doc`. |
| `file`          | The file the row stands for, which people can drag out. Dragging runs `drag`. Tab hands it to a spot that takes files. |
| `url`, `text`   | The value the row stands for. Tab hands it, with the row's title, to a spot that takes its kind. |
| `type`          | What the value is: `image`, `video`, `audio`, `text`, `link`, `color`, `file`, `folder` or `spot`. Without it, Openspot works it out from the value. |
| `text.file`     | A file that holds the whole `text`, when the row shows only its start. Tab hands the whole text. |
| `app`           | The bundle ID of the app the value came from. Tab hands it with the value. |
| `close`         | `false` keeps the panel open after a press.                               |
| `shake`         | `true` lets a shake be the key the row records.                           |
| `open.title`    | The words of Return on this row.                                          |
| `wait`          | What the row says under its title while its press waits, such as Reading the page. |
| `route`         | The page a press opens, with no run of `press`.                           |
| `route.title`   | The title of that page, the row's title by default.                       |
| `route.replace` | `true` replaces the sheet that shows.                                     |
| `route.query`   | The text the field holds on that page, such as `on:2026-11-26 `.          |
| `session`       | The id of a session in the timeline. A press opens it again, with no run of `press`, and keeps the panel open. |
| `query`         | The text a press puts in the field of this page, with no run of `press`, such as `spot:notes `. |

Any other key, such as `path=`, is the row's own, and comes back as `input.item.path=` when people press it.

## What each word gets

Openspot runs your script with a word, such as `ports.sh press`, and sends its inputs on stdin as `input.<name>=`
lines, then your settings as `setting.<name>=` lines.

| Word                 | Comes                                              | Inputs                                               |
| -------------------- | -------------------------------------------------- | ---------------------------------------------------- |
| `show`               | When Openspot needs what to show.                  | `event`: `panel.open`, `sheet.open`, `spot.want` or `spot.change`; `route`, the page, empty for the first. |
| `press`              | When people press a row.                           | `item`, and `item.<key>` for each key of the row.    |
| `drag`               | When people drag rows that have a `file` out.      | `item`, once for each row.                           |
| `search`             | At each text of the panel's search that matches.   | `text`; `alt`, the texts people may have meant, such as in another keyboard layout. |
| `every`              | Each `every` seconds.                              | none                                                 |
| `schedule`           | At each cron line.                                 | `cron`, the line; `late`, the seconds since it was due. |
| `command`            | At `/<word>` in the panel's search.                | `name`, the word; `text`, the rest of the line.      |
| `drop`               | When people drop files on your card, or hand it files with Tab. | `file`, once for each file.                          |
| `<event>`            | When an event of `[on]` comes.                     | `value`, the event's value.                          |
| `sheet.text`         | At each change of your sheet's search field.       | `value`, the text; `alt`.                            |
| `sheet.more`         | When the list of your sheet is scrolled near its end. Print the next rows, or nothing at the end. | `after`, the id of the last row; `value`, the search text. |
| `<binding>.<event>`  | When a spot you bind sends the event.              | The event's values.                                  |
| `<action>`           | When people, a timer or another spot run it.       | Its inputs, and `item` from a row.                   |
| `<button>`           | When people press the button.                      | `item`, the selected row, from the ⌘K menu.          |
| `<field>`, `<switch>`, `<choice>` | When its value changes.               | `value`, the new value.                              |
| `<setting>`          | When `openspot setting change <setting>` runs, for a setting that isn't a `secret` and has no `options`. | none |

## Environment variables

| Variable          | Is                                                                 |
| ----------------- | ------------------------------------------------------------------ |
| `OPENSPOT_ID`     | The id of your spot.                                               |
| `OPENSPOT_DATA`   | The folder where your spot keeps what lasts.                       |
| `OPENSPOT_SH`     | The path of the shell helper.                                      |
| `OPENSPOT_STAYS`  | `1` when Openspot keeps your script running, as `stay = true` asks. |
| `PATH`            | The folder of the `openspot` command, then the `PATH` Openspot started with, then `/opt/homebrew/bin` and `/usr/local/bin`, then `/usr/bin`, `/bin`, `/usr/sbin` and `/sbin`. Your login shell's paths aren't on it. |
| `LC_ALL`          | `en_US.UTF-8`.                                                     |

## The shell helper

`. "$OPENSPOT_SH"` reads stdin once and gives these functions. Once it's loaded, read stdin only with `value` or
`openspot_input`.

| Function                                     | Does                                                                          |
| -------------------------------------------- | ----------------------------------------------------------------------------- |
| `value <name>`                               | Prints each value of an input, such as `value item`, or of a line, such as `value setting.city`. |
| `openspot_input`                             | Prints stdin as it came.                                                      |
| `openspot_has <name>`                        | Succeeds when stdin holds the input or the line, even empty, as each field of a form comes. |
| `esc <text>`                                 | Prints a text as one value, with `\n` and `\\`.                               |
| `openspot_kv <key> <value>`                  | Prints one line, with its value escaped.                                      |
| `openspot_item <id> <title> [detail] [icon]` | Prints a blank line, then one `item` block.                                   |
| `openspot_items [kind]`                      | Prints a block for each line of stdin: id, title, detail and icon, split by tabs. |
| `openspot_value <key> <text>`                | Prints each value of a key in a text, such as what a command printed.         |
| `openspot_rows <key>...`                     | Prints a line of tab-separated values for each block of stdin.                |
| `openspot_keep <file> [text]`                | Writes the text, or stdin, to the file whole, so a stop never leaves half of it. |
| `openspot_toggle <file> <line>`              | Adds the line to the file when the file lacks it, and takes it out when it holds it. |
| `openspot_foot <act> <title> <leave> <title> [wait]` | Prints the big buttons at the foot of a sheet: the act on `⌘⏎`, when its title is given, then a button that leaves. |
| `openspot_paste <text>`                      | Pastes the text into the front app. It needs `clipboard` in `uses`.           |
| `openspot_serve <function> "$@"`             | Runs the function for each word; see [Keep your spot running](../further/staying.md). |
