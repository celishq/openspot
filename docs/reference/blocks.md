# Blocks

Your spot prints a frame: a tree of blocks. Openspot draws the tree. [The protocol](protocol.md) says how the lines
are written; this page says what each block is and which keys it takes.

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

The head comes first and isn't drawn. Each other block starts with its kind and its id, such as `item=4120`.

## Each kind owns its keys

Every kind takes three keys:

| Key      | Is                                                                    |
| -------- | --------------------------------------------------------------------- |
| The kind | Its first line: the kind, and the block's id, such as `item=4120`.    |
| `parent` | The id of the block it sits in.                                       |
| `class`  | Its [classes](classes.md). `class=grow` takes the free height of its box. |

Each other key belongs to the kinds whose table lists it, and means one thing. A key that its kind doesn't take is an
unknown key, and a kind that Openspot doesn't know is an unknown kind; [Versions](../../SPOTS.md#versions) says what
Openspot does with each. A kind that Openspot adds in a later version has a dot, such as `chart.line`. A view's name
never has one, so the two never meet.

There are nine kinds: eight that Openspot draws, and a view, which your spot draws.

| Kind                  | Is                                          |
| --------------------- | ------------------------------------------- |
| [`box`](#boxes)       | A box that lays out the blocks inside it.   |
| [`item`](#items)      | A row.                                      |
| [`text`](#text)       | Words.                                      |
| [`number`](#numbers)  | A number, or the sum of the numbers inside it. |
| [`picture`](#pictures) | An image.                                  |
| [`button`](#buttons)  | A verb people press.                        |
| [`field`](#fields)    | A parameter people set, drawn live.         |
| [`option`](#options)  | One choice of a field.                      |
| [A view](#views)      | A block your SwiftUI file draws.            |

The Playground opens the example of each kind, so you can change it and see what it draws.

## The head

The first block of an answer starts with `frame=` or `form=`, as [The answer](protocol.md#the-answer) says. It takes
these keys too:

| Key          | Is                                                                                   |
| ------------ | ------------------------------------------------------------------------------------ |
| `title`      | The title of the card, and of the open sheet's header while it shows this answer.   |
| `detail`     | The line under the card's title, and under the sheet's title.                       |
| `icon`       | An icon of the card and of the sheet's header in place of the spot's, while the action that prints it runs. It breathes. |
| `class`      | The classes of the whole sheet. With it, the frame has a layout.                     |
| `active`     | `true` when your spot's thing is on, such as a timer that runs.                      |
| `progress`   | How much of the work is done, from 0 to 1.                                           |
| `wait`       | In a form, what Save says while the form is sent, such as Reading the page.          |

When more than one block shows on the card or in the menu bar, the first block of the frame leads.

## Selected blocks

People select a block with the arrows or the pointer. An `item` can be selected, and `selectable=false` turns that off.
A block of any other kind can be selected with `selectable=true`, and then it also takes `action`, `wait` and `close`,
as an [item](#items) does.

A selected block has three things:

- Its [peek](../show/peek.md): a `box` with `role=peek` whose `parent` is the block. `⌘P` shows it.
- Its `⌘K` menu.
- Its action on Return: its `action`. With no `action=`, a button runs the action of its id, and any other kind runs `press`.

So every selectable block has an action. A press sends back the block's id as `input.openspot.item`, and
`input.openspot.item.data.<key>` for each `data.*` key of an item. Nothing else of the block comes back: its title is for display.

## Boxes

A `box` lays out the blocks whose `parent` names it, in the order you print them.

| Key          | Is                                                                                |
| ------------ | --------------------------------------------------------------------------------- |
| `role`       | `list` for the list of the frame, or `peek` for the peek of the block its `parent` names. |
| `recents`    | On a list, `false` keeps the order you print instead of the blocks pressed last first. |
| `hotkeys`    | On a list, `true` presses each of the first nine selectable blocks with ⌘1 to ⌘9, which show while ⌘ is held, and keeps the order you print, so a number stays on its block. An item that hides `press` takes no number. |
| `selectable` | `true` lets people [select](#selected-blocks) the box.                            |

A box with `role=list` lays out its children of any kind. The arrows move among the ones that can be selected. The
box never makes a child selectable. A frame holds one list at most, and a list alone gives the frame a layout. With
`class=grid grid-cols-4`, it shows its children as tiles. A `box` inside it is a group.

```ini
frame=
class=gap-inner

box=row
class=flex-row gap-inner

text=left
parent=row
class=grow
value=Left

text=right
parent=row
class=grow
value=Right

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

## Items

An `item` is a row. A press runs `press`, or its `action`.

| Key             | Is                                                                        |
| --------------- | ------------------------------------------------------------------------- |
| `title`         | The first line of the row, the id by default.                             |
| `detail`        | The line under the title.                                                 |
| `icon`          | An SF Symbol, an emoji, an image file or a web image beside its words.    |
| `color`         | A dot on its icon, as `#rrggbb` or `accent`, `good`, `warn` or `bad`.     |
| `badge`         | An SF Symbol in the corner of the icon, such as the kind of the row.      |
| `checked`       | `true` shows a checkmark.                                                 |
| `keywords`      | A word that finds the row but doesn't show. Repeat it for each word.      |
| `pin`           | `top` or `bottom`: the edge the row stays at while the rest scroll.       |
| `hides`         | A button of the ⌘K menu the row doesn't offer, one line each.             |
| `file`          | The file the row stands for, which people can drag out. Dragging runs `drag`. Tab hands it to a spot that takes files. |
| `url`, `text`   | The value the row stands for. Tab hands it, with the row's title, to a spot that takes its kind. Openspot works out what the value is, such as an image or a colour. |
| `text.file`     | With `text`, a file that holds the whole text when the row shows only its start. Tab hands the whole text it reads from the file. |
| `app`           | The bundle ID of the app the value came from. Tab hands it with the value. |
| `action`        | What a press runs in place of `press`.                                    |
| `wait`          | What the row says under its title while its press waits, such as Reading the page. |
| `close`         | `false` keeps the panel open after a press.                               |
| `selectable`    | `false` keeps people from [selecting](#selected-blocks) the row.          |
| `data.<key>`    | A key of your own, such as `data.path=`, which comes back as `input.openspot.item.data.path=` when people press the row. |

Openspot never names a key `data.<key>`, so your own keys never meet one of its own.

`action=` says what a press runs, on an item, a button or a field. One word runs that action of your spot, which
[`[actions]`](spot-toml.md#actionsid) declares. More words run an `openspot` command, written without `openspot`,
such as `action=route push detail/a --title Report`. Each `action=` line runs in order, and the first that fails stops
the rest. With no `action=`, a selected button runs the action of its id, and any other selected block runs `press`, which needs no declaration.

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
value=Milk, bread, eggs and tea
```

## Text

A `text` is words.

| Key          | Is                                                                    |
| ------------ | --------------------------------------------------------------------- |
| `value`      | The words.                                                            |
| `color`      | The colour of the words, as `#rrggbb` or `accent`, `good`, `warn` or `bad`. |
| `selectable` | `true` lets people [select](#selected-blocks) it.                     |

A class sets its font, such as `font-title` or `font-detail`.

```ini
frame=
class=gap-inner

text=song
class=font-title
value=Night drive
color=#ff9500

text=time
class=font-detail
value=2:14 / 3:40
```

## Numbers

A `number` is one value, or the sum of the numbers whose `parent` names it.

| Key          | Is                                                                    |
| ------------ | --------------------------------------------------------------------- |
| `title`      | What the number counts.                                               |
| `detail`     | A line under a bar, or under the value inside a big ring, such as `2:10 left`. |
| `value`      | The value. A series takes one `value=` for each point, and `-` for a gap. |
| `max`        | The top of its range: a full ring or bar.                             |
| `unit`       | The unit, as in `84%`.                                                |
| `display`    | Words in place of the value, and none when it's empty.                |
| `variant`    | Its look: `ring`, `bar`, `list`, its parts as rows of their colour, title and value, or `series`, a bar for each point. With none, it shows as words. |
| `add`        | The points that a series adds after its last.                         |
| `keep`       | The most points a series holds, 60 by default and 600 at most by default. |
| `color`      | Its colour, as `#rrggbb` or `accent`, `good`, `warn` or `bad`. A part draws it as its share of the bar or the ring. |
| `selectable` | `true` lets people [select](#selected-blocks) it.                     |

```ini
frame=
class=gap-inner

number=battery
title=Battery
value=68
max=100
unit=%
variant=ring

number=disk
title=Disk
variant=bar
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
```

## Pictures

A `picture` is an image that fills its room. With a colour class, such as `text-accent`, it fits its room at its left,
and an SVG paints each `currentColor` in that colour and keeps its other colours; any other image shows only its
shape, in that colour.

| Key          | Is                                                                    |
| ------------ | --------------------------------------------------------------------- |
| `value`      | The image: an SF Symbol, an emoji, an image file, a web image or a colour as `#rrggbb`. |
| `selectable` | `true` lets people [select](#selected-blocks) it.                     |

```ini
frame=
class=gap-inner

picture=weather
class=h-20 text-accent
value=cloud.sun.fill

picture=art
class=h-56
value=/System/Library/Desktop Pictures/.thumbnails/Sequoia.heic
```

## Buttons

A `button` is a verb people press. With no `action=`, it runs the action of its id, which
[`[actions]`](spot-toml.md#actionsid) declares.

| Key          | Is                                                                    |
| ------------ | --------------------------------------------------------------------- |
| `title`      | Its words.                                                            |
| `icon`       | An SF Symbol, an emoji or an image file beside its words.             |
| `action`     | What a press runs, as on an [item](#items).                           |
| `wait`       | What it says while its press waits.                                   |
| `close`      | `false` keeps the panel open after a press.                           |
| `shortcut`   | Its key, such as `cmd+r`.                                             |
| `scope`      | `item` or `spot`: a row of the ⌘K menu of the selected block, or of the spot. |
| `confirm`    | Words that ask for a second press.                                    |
| `placeholder` | Words it shows while people type its text. With it, the button is a command that takes typed text, such as `45`. |

A button is a row of the ⌘K menu when it has a `scope`, sits inside the list or a peek, or is in a frame with no
layout. Anywhere else, it draws where the layout puts it. `button=press` names Return, and its `title` shows in the
footer; one whose `parent` names a row or a number names Return for that block alone. A button whose `parent` names another button is a row of that button's submenu, and a button with children
opens its submenu and runs nothing itself.

A button with `scope=spot` and `shortcut=cmd+n` makes something new, such as a note. While the search is empty, it is also the first row
of the sheet's list, selected, so Return runs it.

```ini
frame=
class=flex-row gap-inner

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

## Fields

A `field` draws a parameter, live. With no `action=`, a change runs the action of its id, with its new value as
`input.openspot.value`. A text field sends as people type, and a slider as they drag.

| Key           | Is                                                                   |
| ------------- | -------------------------------------------------------------------- |
| `title`       | Its name.                                                            |
| `value`       | Its value. A `[choice]` takes one `value=` for each choice.          |
| `type`        | The type of its value, `text` by default.                            |
| `variant`     | Its look.                                                            |
| `min`, `max`  | The range of a slider, 0 and 100 by default.                         |
| `placeholder` | The words it shows while it's empty.                                 |
| `required`    | `true` keeps Return from sending a form while it's empty.            |
| `readonly`    | `true` shows the value and takes no change.                          |
| `shake`       | `true` lets a `shortcut` field record a shake of the mouse too.      |
| `action`      | What a change runs, as on an [item](#items).                         |
| `selectable`  | `true` lets people [select](#selected-blocks) it.                    |

A field's `type` is one of the [types](spot-toml.md#types), so a field draws a parameter as it is:

| `type`      | Draws                                                     |
| ----------- | --------------------------------------------------------- |
| `text`      | One line of text.                                         |
| `number`    | A number.                                                 |
| `url`       | An address.                                               |
| `date`      | A day or a time.                                          |
| `duration`  | A number of seconds.                                      |
| `bool`      | A switch, on or off.                                      |
| `choice`    | A menu of its options, one chosen. With none yet, it spins. |
| `[choice]`  | Its options as rows, any number chosen.                   |
| `file`      | A file people choose.                                     |
| `secret`    | Words that don't show.                                    |
| `shortcut`  | A key that people record.                                 |

`variant` gives a field its look:

| `variant`   | Look                                                      |
| ----------- | --------------------------------------------------------- |
| `multiline` | Text of many lines.                                       |
| `slider`    | A number between `min` and `max`.                         |
| `search`    | Text that searches the rows. Its `placeholder`, such as `Search or type minutes`, names what the sheet's field searches. |
| `list`      | The options of a `choice` as rows, one chosen.            |
| `swatches`  | The options of a `choice` as colours, one chosen.         |
| `tick`      | A `bool` as a checkbox, in place of a switch.             |

```ini
frame=
class=gap-inner

field=name
title=Name
placeholder=Type a name

field=volume
title=Volume
type=number
variant=slider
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

## Options

An `option` is one choice of the field its `parent` names.

| Key      | Is                                                                        |
| -------- | ------------------------------------------------------------------------- |
| `title`  | Its words.                                                                |
| `value`  | What the field takes when people choose it, its id by default.            |
| `icon`   | An SF Symbol or an emoji beside its words.                                |
| `color`  | Its colour, which a field of variant `swatches` draws.                    |

```ini
frame=
class=gap-inner

field=folder
class=h-32
type=choice
variant=list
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

## Views

A view is a block your SwiftUI file draws, named by the file: `views = ["week.swift"]` makes the kind `week`. Its name
has no dot. It takes any key of its own, which the file reads; see [Draw your own view](../further/views.md).

```ini
frame=

week=chart
class=h-16
value=3
value=1
value=2
```
