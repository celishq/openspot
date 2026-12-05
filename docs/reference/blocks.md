# What your script prints

Your script prints a frame: a tree of blocks, each a few `key=value` lines. Openspot draws the tree.

```text
the lines it prints        the tree Openspot draws
-------------------        ------------------------------------------
frame=                 ->   head     Ports, 2 listening
title=Ports                 |
detail=2 listening          |
                            |
box=list               ->   +-- box      role=list
role=list                   |    |
                            |    |
item=4120              ->   |    +-- item     :3000  node
parent=list                 |    |
title=:3000                 |    |
detail=node                 |    |
                            |    |
item=5432              ->   |    +-- item     :5432  postgres
parent=list                 |
title=:5432                 |
detail=postgres             |
                            |
button=refresh         ->   +-- button   Refresh  cmd+r
title=Refresh
shortcut=cmd+r
```

The head comes first and isn't drawn. Each other block starts with its kind and its id, such as `item=4120`, and
`parent=` puts it inside another block.

## Lines

How Openspot reads what you print.

| Rule                 | Is                                                                                  |
| -------------------- | ----------------------------------------------------------------------------------- |
| `key=value`          | One line. It splits at the first `=`.                                               |
| The first key        | The kind of the block, and its id, such as `item=4120`.                             |
| `parent=<id>`        | Puts the block inside the block with that id.                                       |
| A blank line         | Ends a block.                                                                       |
| `\n` and `\\`        | A new line and a backslash inside a value. `esc` of the shell helper writes them.  |
| An empty value       | No value.                                                                           |
| The same key again   | One more value of a list, such as each `keywords=` of a row.                        |
| `---`                | Ends a frame. Openspot draws each frame as it comes.                                |

A list repeats its key, once for each value. A value never holds a list: no commas, tabs or `k=v` inside it.

The first frame replaces what shows, and so does a later one that starts with `frame=`. A later frame without it
changes only the blocks it prints: a known id changes only the keys it prints, and a new id joins the end.

A value that comes from data, such as a file name, must not add a line. Print it with `esc` or `openspot_kv` of the
[shell helper](#the-shell-helper), or make sure it holds no new line.

## Unknown words

`openspot check` fails on a word it doesn't know. When Openspot reads one from a spot that runs, it goes on:

| Unknown word            | What Openspot does                                                       |
| ----------------------- | ------------------------------------------------------------------------ |
| A key                   | Skips it and logs it once, so a spot written for a later Openspot runs. |
| A kind of block         | Draws the block's `title` and `detail`.                                  |

A kind that Openspot adds in a later version has a dot, such as `chart.line`. A view's name never has one, so the two
never meet.

## How a run ends

By default, `show` has 10 seconds to print its first block, or Openspot stops it, and each other run has 60 seconds. A
run that waits on the person, such as a form, has no limit.

A run fails when it prints `error=`, exits with a code other than 0, or is a `show` that prints nothing but writes to
stderr. People see the `error` message, or else the last line your script wrote to stderr. When `show` prints nothing
and writes nothing to stderr, the sheet says Nothing here yet. The Timeline keeps each failure with the whole run, under
`spot:<id>` and `tag:failure`.

A program your script starts reads the script's stdin. Close it with `</dev/null`, as in `curl "$url" </dev/null`.

## The first block

The first block of an answer says what the answer is, and it isn't drawn. It starts with one of three keys:

| Key      | The answer is                                                                         |
| -------- | ------------------------------------------------------------------------------------- |
| `frame`  | Blocks to draw. Its value is the route of the page the frame is for, empty for the first sheet. |
| `form`   | A form that asks the person for the inputs of an action. Its value is the action, such as `form=rename`: its fields are that action's inputs, and Return calls it. It takes the place of `frame`. |
| `error`  | A failure, with its message, which people see. `link=<url>` names a page that helps them fix it. |

`out.<name>=` lines are the outputs of an action, such as `out.path=/tmp/a.png`. They may follow any answer.

The head of a frame or a form also takes these keys:

| Key          | Is                                                                                   |
| ------------ | ------------------------------------------------------------------------------------ |
| `title`      | The title of the card, and of the open sheet's header while it shows this answer.   |
| `detail`     | The line under the card's title, and under the sheet's title.                       |
| `icon`       | An icon of the card and of the sheet's header in place of the spot's, while the action that prints it runs. It breathes. |
| `class`      | The classes of the whole sheet. With it, the frame has a layout.                     |
| `lead`       | The id of the block that the card and the menu bar show, when there's more than one. |
| `level`      | How much the frame needs the person: `quiet`, `info` (the default), `needs-you`, or `now`, which needs the use `interrupt`. Openspot decides when the person sees it. It clears when the next frame drops it. |
| `active`     | `true` when your spot's thing is on, such as a timer that runs.                      |
| `progress`   | How much of the work is done, from 0 to 1.                                           |
| `wait`       | In a form, what Save says while the form is sent, such as Reading the page.          |
| `send`       | In a form, `true` sends it as soon as it opens, when no required field is empty.    |

## Kinds of block

A block's first line is its kind and its id, such as `item=4120`. There are nine kinds: eight that Openspot draws, and
a view, which your spot draws.

| Kind      | Is                                     | Its own keys                                                         |
| --------- | -------------------------------------- | -------------------------------------------------------------------- |
| `box`     | A box that lays out the blocks whose `parent` names it. | `role`, `list` for the list of rows or `peek` for the [peek](../show/peek.md) of the row its `parent` names; `recents`, on a list, `false` keeps the order you print instead of the rows pressed last first; `hotkeys`, on a list, `true` presses each of the first nine rows with ⌘1 to ⌘9, which show while ⌘ is held, and keeps the order you print, so a number stays on its row. A row that hides `press` takes no number. |
| `item`    | A row. A press runs `press`, or its `action`. | See [Items](#items).                                                 |
| `text`    | Words.                                 | `value`, the value on a card.                                        |
| `number`  | One value, or the sum of the numbers whose `parent` names it. | `value`, one `value=` for each point of a series, `-` for a gap; `max`, the top of its range, a full ring or bar; `unit`, as in `84%`; `display`, words in place of the value, and none when it's empty; `type`, `ring`, `bar`, `list`, its parts as rows of their colour, title and value, or `series`, a bar for each point; `add`, the points that a series adds after its last; `keep`, the most points a series holds, 60 by default and 600 at most by default. |
| `picture` | An image that fills its room. With a colour class, such as `text-accent`, it fits its room at its left, and an SVG paints each `currentColor` in that colour and keeps its other colours; any other image shows only its shape, in that colour. | `value`, the image: an SF Symbol, an emoji, an image file, a web image or a colour as `#rrggbb`. |
| `button`  | A verb people press.                   | `action`, as a row's; `wait`, as a row's; `close`, as a row's; `scope`, `item` or `spot` in the ⌘K menu; `shortcut`, such as `cmd+r`; `confirm`, words that ask for a second press. |
| `field`   | A parameter people set, drawn live.    | `value`; `type`, the type of its value, which [Fields](#fields) lists; `min` and `max`, the range of a slider, 0 and 100 by default; `placeholder`; `required`; `readonly`; `action`, as a row's; `recording`, while a `shortcut` field records. |
| `option`  | One choice of the field its `parent` names. | `value`, what the field takes when people choose it, its id by default. |
| A view    | A block your SwiftUI file draws, named by the file, such as `week=`. Its name has no dot. | Any key; see [Draw your own view](../further/views.md). |

A frame holds one list at most, and a list alone gives the frame a layout. With `class=grid grid-cols-4`, it shows its
rows as tiles. A `box` inside it is a group, headed by its `title`.

A button is a row of the ⌘K menu when it has a `scope`, sits inside the list, or is in a frame with no layout. Anywhere
else, it draws where the layout puts it. `button=press` names Return, and its `title` shows in the footer.

A button with `scope=spot` and `shortcut=cmd+n` makes a new item. While the search is empty, it is also the first row
of the sheet's list, selected, so Return runs it.

`action=` on a row, a button or a field says what a press or a change runs. One word runs that action of your spot,
which [`[actions]`](spot-toml.md#actionsid) declares. More words run an `openspot` command, written without `openspot`,
such as `action=route push detail/a --title Report`. Each `action=` line runs in order, and the first that fails stops
the rest. With no `action=`, a button or a field runs its id, which is a declared action too, and a row runs `press`.

A field runs with its new value as `input.os.value`. A text field sends as people type, and a slider as they drag. A
field of class `search` searches the rows, and its `placeholder`, such as `Search or type minutes`, names what the
sheet's field searches.

## A frame of each kind

The Playground opens each of these frames, so you can change it and see what it draws.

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

box=list
role=list
class=grow
hotkeys=true

item=4120
parent=list
title=:3000
detail=node

item=5432
parent=list
title=:5432
detail=postgres
```

### `item`

```ini
frame=

item=report
title=Report.pdf
detail=Nov 22
icon=doc
data.path=/Users/you/Downloads/Report.pdf

item=note
title=Groceries
detail=4 things
checked=true
keywords=shopping
keywords=food

box=preview
role=peek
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

number=disk
title=Disk
type=bar
max=500
unit=GB

number=apps
parent=disk
title=Apps
value=120
color=accent

number=photos
parent=disk
title=Photos
value=60
color=good

number=load
title=Load
type=series
unit=%
value=3
value=5
value=4
value=-
value=7
value=9
```

### `picture`

```ini
frame=
class=gap-part

picture=weather
class=h-20 text-accent
value=cloud.sun.fill

picture=art
class=h-56
value=/System/Library/Desktop Pictures/.thumbnails/Sequoia.heic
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
type=number
class=slider
value=40

field=awake
title=Keep awake
type=bool
value=true

field=quality
title=Quality
type=choice
value=high

option=high
parent=quality
title=High quality

option=low
parent=quality
title=Low quality
```

### `option`

```ini
frame=
class=gap-part

field=folder
class=h-32 list
type=choice
value=documents

option=documents
parent=folder
title=Documents
icon=doc

option=downloads
parent=folder
title=Downloads
icon=arrow.down.circle
```

## Keys of every block

| Key      | Is                                                                    |
| -------- | --------------------------------------------------------------------- |
| `parent` | The id of the box, row or field it sits in.                           |
| `class`  | Its [classes](classes.md). `class=grow` takes the free height of its box. |
| `title`  | The first line of its words.                                          |
| `detail` | The line under the title.                                             |
| `icon`   | An SF Symbol, an emoji, an image file or a web image beside its words. |
| `color`  | Its own colour, as `#rrggbb` or `accent`, `good`, `warn` or `bad`. Its words, the ring of a switch and [`bg-current`](classes.md#fills-edges-and-corners) take it, and so does each block inside it that has none. A number draws it as a bar at its edge, and a field of class `swatches` draws each option in the option's colour. |

## Items

| Key             | Is                                                                        |
| --------------- | ------------------------------------------------------------------------- |
| `title`         | The first line of the row, the id by default.                             |
| `checked`       | `true` shows a checkmark.                                                 |
| `badge`         | An SF Symbol in the corner of the icon, such as the kind of the row.      |
| `keywords`      | A word that finds the row but doesn't show. Repeat it for each word.      |
| `place`         | Where the row sits in your spot, which the panel's search shows.          |
| `pin`           | `top` or `bottom`: the edge the row stays at while the rest scroll.       |
| `hides`         | A button of the ⌘K menu the row doesn't offer, one line each.             |
| `file`          | The file the row stands for, which people can drag out. Dragging runs `drag`. Tab hands it to a spot that takes files. |
| `url`, `text`   | The value the row stands for. Tab hands it, with the row's title, to a spot that takes its kind. Openspot works out what the value is, such as an image or a colour. |
| `text.file`     | A file that holds the whole `text`, when the row shows only its start. Tab hands the whole text. |
| `app`           | The bundle ID of the app the value came from. Tab hands it with the value. |
| `action`        | What a press runs in place of `press`; see [Kinds of block](#kinds-of-block). `action=route push apple` opens the page `apple`. |
| `wait`          | What the row says under its title while its press waits, such as Reading the page. |
| `close`         | `false` keeps the panel open after a press.                               |
| `data.<key>`    | A key of your own, such as `data.path=`, which comes back as `input.os.item.data.path=` when people press the row. |

Openspot never names a key `data.<key>`, so your own keys never meet one of its own. A press sends back only the row's
id, as `input.os.item`, and `input.os.item.data.<key>` for each `data.*` key. Nothing else of the row comes back: its
title is for display.

## Fields

A field's `type` is one of the [types](spot-toml.md#types), so a field draws a parameter as it is. With no `type`, it
is `text`.

| `type`      | Draws                                                     |
| ----------- | --------------------------------------------------------- |
| `text`      | One line of text.                                         |
| `number`    | A number.                                                 |
| `url`       | An address.                                               |
| `date`      | A day or a time.                                          |
| `duration`  | A number of seconds.                                      |
| `bool`      | A switch, on or off.                                      |
| `choice`    | A menu of its options, one chosen. With none yet, it spins. |
| `[choice]`  | Its options as rows, any number chosen, one `value=` each. |
| `file`      | A file people choose.                                     |
| `secret`    | A text that doesn't show.                                 |
| `shortcut`  | A key that people record.                                 |

A class gives a field its look:

| Class       | Look                                                      |
| ----------- | --------------------------------------------------------- |
| `multiline` | Text of many lines.                                       |
| `slider`    | A number between `min` and `max`.                         |
| `search`    | Text that searches the rows.                              |
| `list`      | The options of a `choice` as rows, one chosen.            |
| `swatches`  | The options of a `choice` as colours, one chosen.         |

## What each word gets

Openspot runs your script with a word, such as `ports.sh press`, and sends its inputs on stdin, then your settings as
`setting.<name>=` lines. [Words Openspot calls](spot-toml.md#words-openspot-calls) says when each word comes and its
mode.

An input you declare comes as `input.<name>=`. Each input that Openspot adds comes under `input.os.`, such as
`input.os.query=`. You never name an input `os`, and Openspot names no other, as with `data.` on a row.

| Word                 | Inputs                                                                                 |
| -------------------- | -------------------------------------------------------------------------------------- |
| `show`               | `os.event`: `panel.open`, `sheet.open`, `spot.want` or `spot.change`; `os.value`, the bundle ID of the front app on `panel.open`; `os.route`, the page, empty for the first. |
| `search`             | `os.query`, the text; `os.alt`, once for each text people may have meant, such as in another keyboard layout. Print rows, or nothing. |
| `every`              | none                                                                                   |
| `sheet.text`         | `os.value`, the text; `os.alt`.                                                        |
| `sheet.more`         | `os.after`, the id of the last row; `os.value`, the search text. Print the next rows, or nothing at the end. |
| `cache.<name>`       | none                                                                                   |
| `attachment.pick`    | none                                                                                   |
| `press`              | `os.item`, and `os.item.data.<key>` for each `data.*` key of the row.                 |
| `drag`               | `os.item`, once for each row.                                                          |
| `command`            | `os.name`, the word; `os.text`, the rest of the line.                                  |
| `schedule`           | `os.cron`, the line; `os.late`, the seconds since it was due.                          |
| `<action>`           | Its inputs. From a row, `os.item`; from a field, `os.value`, its new value; in a dry-run, `os.dry-run=true`. Files that people drop, pick or hand on with Tab come to an input of type `[file]`; see [the actions of spot.toml](spot-toml.md#actionsid). |
| `setting.change`     | `os.name`, the setting.                                                                |
| `app.front`          | `os.value`, its bundle ID.                                                             |
| `app.update`         | `os.value`, its version.                                                               |
| `access.change`      | `os.value`, the access, such as `screen`.                                              |
| `system.load`        | `os.cpu` and `os.memory`, each a percent.                                              |
| `power.change`       | `os.value`: `ac`, `battery` or `ups`.                                                  |
| `disk.mount`         | `os.value`, its path.                                                                  |
| `device.connect`     | `os.value`, its name.                                                                  |
| Another event of Openspot | none                                                                              |
| `<binding>.<event>`  | The event's values, as the sender declares them in [`[events]`](spot-toml.md#eventsname). |

## Stay framing

A spot with [`stay = true`](spot-toml.md#keys) runs once and gets each word on stdin. Each word comes as one block:
`call=` with a number, `arg=` with the word, then its inputs and settings, and a blank line.

```text
call=7
arg=system.load
input.os.cpu=12
input.os.memory=40
```

The program answers in frames, each ended by `---`. A frame that starts with `call=7` belongs to that call, and so does
each frame after it until `end=7`. A frame `end=7` ends the call:

```text
call=7
---
frame=
title=CPU 12%
---
end=7
---
```

`---` ends a frame: Openspot draws it, and the call goes on, so the program may print more frames for it. `end=<n>`
ends the call: its last frame is its answer, and the caller stops waiting. A frame outside a call, such as a new list
after `end=7`, shows at once. A block `stop=7` on stdin asks the program to stop that call. When Openspot closes stdin,
end the program, with each program it started.
[Without the helper](../further/staying.md#without-the-helper) shows a spot that prints these lines.

## Environment variables

| Variable          | Is                                                                 |
| ----------------- | ------------------------------------------------------------------ |
| `OPENSPOT_ID`     | The id of your spot.                                               |
| `OPENSPOT_DATA`   | The folder where your spot keeps what lasts.                       |
| `OPENSPOT_SH`     | The path of the shell helper.                                      |
| `OPENSPOT_LINK`   | A token of the link to Openspot, which also comes as descriptor 11, for a language whose process tools close descriptor 11. |
| `OPENSPOT_STAYS`  | `1` when Openspot keeps your script running, as `stay = true` asks. |
| `PATH`            | The folder of the `openspot` command, then the `PATH` Openspot started with, then `/opt/homebrew/bin` and `/usr/local/bin`, then `/usr/bin`, `/bin`, `/usr/sbin` and `/sbin`. Your login shell's paths aren't on it. |
| `LC_ALL`          | `en_US.UTF-8`.                                                     |

## The shell helper

`. "$OPENSPOT_SH"` reads stdin once and gives these functions. Once it's loaded, read stdin only with `value` or
`openspot_input`.

| Function                                     | Does                                                                          |
| -------------------------------------------- | ----------------------------------------------------------------------------- |
| `value <name>`                               | Prints each value of an input, such as `value os.item.data.path`, or of a line, such as `value setting.city`. |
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
| `openspot_paste <text>`                      | Pastes the text into the front app. It needs `paste` in `uses`.               |
| `openspot_serve <function> "$@"`             | Runs the function for each word; see [Keep your spot running](../further/staying.md). |
