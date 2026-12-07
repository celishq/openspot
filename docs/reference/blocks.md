# Blocks

Your spot prints a frame, a tree of blocks, and Openspot draws it. This page lists each kind of block and its keys.
[The protocol](protocol.md) shows how to write the lines.

```text
frame=          ->  head      Ports          (not drawn)
title=Ports
                    |
box=list        ->  +-- box   role=list
role=list           |    |
                    |    |
item=4120       ->  |    +-- item   :3000  node
parent=list         |
title=:3000         |
detail=node         |
                    |
button=refresh  ->  +-- button   Refresh
title=Refresh
```

Each block but the head starts with its kind and its id, such as `item=4120`.

## Each kind owns its keys

Every kind takes these keys:

| Key      | Is                                                                        |
| -------- | ------------------------------------------------------------------------- |
| `parent` | The id of the block it sits in.                                           |
| `class`  | Its [classes](classes.md). `class=grow` takes the free height of its box. |

Every other key belongs to the kinds whose table lists it, and means one thing. A kind that a later version adds has a
dot, such as `chart.line`. A view's name never has one. For an unknown key or kind, see
[Versions](protocol.md#versions). The Playground opens an example of each kind.

| Kind                  | Is                                          |
| --------------------- | ------------------------------------------- |
| [`box`](#boxes)       | A box that lays out the blocks inside it.   |
| [`item`](#items)      | One entry of a list.                        |
| [`text`](#text)       | Words.                                      |
| [`number`](#numbers)  | A number, or the sum of the numbers inside it. |
| [`picture`](#pictures) | An image.                                  |
| [`button`](#buttons)  | A verb people press.                        |
| [`field`](#fields)    | A parameter people set, drawn live.         |
| [`option`](#options)  | One choice of a field.                      |
| [A view](#views)      | A block your SwiftUI file draws.            |

## The head

The first block of an [answer](protocol.md#the-answer), `frame=` or `form=`, takes these keys. When several blocks show
on the card or in the menu bar, the first one leads.

| Key          | Is                                                                                   |
| ------------ | ------------------------------------------------------------------------------------ |
| `title`      | The title of the card, and of the sheet while it shows this answer.                  |
| `detail`     | The line under that title.                                                           |
| `icon`       | Replaces the spot's icon in the sheet's header while the sheet shows this answer, and on the card while the action that prints it runs, where it breathes. |
| `class`      | The classes of the whole sheet. With it, the frame has a layout.                     |
| `active`     | `true` while your spot's thing is on, such as a timer.                               |
| `progress`   | How much of the work is done, from 0 to 1.                                           |
| `wait`       | In a form, what Save says while it's sent, such as Reading the page.                 |

## Selected blocks

People select a block with the arrow keys or the pointer. An `item` is selectable unless it has `selectable=false`.
Another kind is selectable with `selectable=true`, and then takes `action`, `wait` and `close`, as an [item](#items)
does.

A selected block has a `⌘K` menu. `⌘P` shows its [peek](../show/peek.md): a `box` with `role=peek` whose `parent` is the
block. Return runs the block's `action`; see [Items](#items). A press sends back only the block's id, as
`input.openspot.item`, and `input.openspot.item.data.<key>` for each `data.*` key of an item.

## Boxes

A `box` lays out its children in the order you print them.

| Key          | Is                                                                                |
| ------------ | --------------------------------------------------------------------------------- |
| `role`       | `list` for the list of the frame, or `peek` for the peek of its `parent`.         |
| `recents`    | On a list, `false` keeps your order, in place of the last pressed first.          |
| `hotkeys`    | On a list, `true` keeps your order and presses the first nine selectable blocks with ⌘1 to ⌘9, shown while ⌘ is held. An item that hides `press` takes no number. |
| `peek`       | On a list, `true` opens the [peek](../show/peek.md) of the selected item when the sheet opens. `⌘P` still closes it. |
| `selectable` | `true` lets people [select](#selected-blocks) the box.                            |

The arrow keys move among a list's selectable children, but a list makes no child selectable. A frame holds one list at
most, and a list alone gives the frame a layout. With `class=grid grid-cols-4`, a list shows its children as tiles. A
`box` inside a list is a group.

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

An `item` is one entry of a list. A press runs `press`, or its `action`.

| Key             | Is                                                                        |
| --------------- | ------------------------------------------------------------------------- |
| `title`         | The first line, the id by default.                                        |
| `detail`        | The line under the title.                                                 |
| `icon`          | An SF Symbol, an emoji, an image file or a web image.                     |
| `color`         | A dot on its icon: `#rrggbb`, `accent`, `good`, `warn` or `bad`.          |
| `badge`         | An SF Symbol in the corner of the icon.                                   |
| `checked`       | `true` shows a checkmark.                                                 |
| `keywords`      | A word that finds the item but doesn't show, once for each.               |
| `pin`           | `top` or `bottom`: the edge it stays at while the rest scroll.            |
| `hides`         | A button of the ⌘K menu it doesn't offer, once for each.                  |
| `file`          | The file the item stands for. A drag out runs `drag`, and Tab hands it on. |
| `url`, `text`   | The value the item stands for, which Tab hands on with its title. Openspot works out its kind, such as a colour. |
| `text.file`     | With `text`, a file of the whole text, which Tab hands on.                |
| `app`           | The bundle ID of the app the value came from.                             |
| `action`        | What a press runs in place of `press`.                                    |
| `wait`          | What it says while its press waits, such as Reading the page.             |
| `close`         | `false` keeps the panel open after a press.                               |
| `selectable`    | `false` keeps it from being [selected](#selected-blocks).                 |
| `selected`      | `true` selects it when the list opens with no words typed, in place of the first item. |
| `data.<key>`    | Your own key, such as `data.path=`, which a press sends back as `input.openspot.item.data.path=`. |

On an item, a button or a field, `action=` says what a press runs:

- One word runs that action of your spot. [`[actions]`](spot-toml.md#actionsid) declares it.
- More words run one `openspot` command, without `openspot`, such as `action=route push detail/a --title Report`.
  Openspot splits the words by a shell's quotes and backslashes but runs no shell, so a pipe or a `$()` is only words.
  The command runs under your spot's uses, and your spot doesn't run. `action=run <binding>.<action>` runs an action of
  a spot you bind. `clipboard paste` reaches the app that was in front before the panel.
- The lines run in order. The first that fails stops the rest and shows its failure.
- With no `action=`, a selected button runs the action of its id. Any other selected block runs `press`, which needs no
  declaration.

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

A `text` is words. A class sets its font, such as `font-title` or `font-detail`.

| Key          | Is                                                                    |
| ------------ | --------------------------------------------------------------------- |
| `value`      | The words.                                                            |
| `color`      | Their colour: `#rrggbb`, `accent`, `good`, `warn` or `bad`.           |
| `selectable` | `true` lets people [select](#selected-blocks) it.                     |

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

A `number` is one value, or the sum of its children.

| Key          | Is                                                                    |
| ------------ | --------------------------------------------------------------------- |
| `title`      | What the number counts.                                               |
| `detail`     | A line under a bar, or under the value in a big ring, such as `2:10 left`. |
| `value`      | The value. A series takes one `value=` for each point, and `-` for a gap. |
| `max`        | The value of a full ring or bar.                                      |
| `unit`       | The unit, as in `84%`.                                                |
| `display`    | Words in place of the value; empty shows none.                        |
| `variant`    | `ring`, `bar`, `list` (its parts as items) or `series` (a bar for each point). With none, it shows as words. |
| `add`        | Points that a series adds after its last.                             |
| `keep`       | The most points a series holds, 60 by default and at most 600 by default. |
| `color`      | `#rrggbb`, `accent`, `good`, `warn` or `bad`, which a part draws as its share. |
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
value=60
color=good
```

## Pictures

A `picture` is an image that fills its space. With a colour class, such as `text-accent`, it fits at the left. An SVG
then paints each `currentColor` in that colour and keeps its other colours. Any other image shows its shape in it.

| Key          | Is                                                                    |
| ------------ | --------------------------------------------------------------------- |
| `value`      | An SF Symbol, an emoji, an image file, a web image or a colour as `#rrggbb`. |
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
| `icon`       | An SF Symbol, an emoji or an image file.                              |
| `action`     | What a press runs, as on an [item](#items).                           |
| `wait`       | What it says while its press waits.                                   |
| `close`      | `false` keeps the panel open after a press.                           |
| `shortcut`   | Its key, such as `cmd+r`.                                             |
| `scope`      | `item` or `spot`: an action of the ⌘K menu of the selected block or of the spot. |
| `confirm`    | What the toast says while a press waits; see [Confirm](spot-toml.md#confirm). |
| `placeholder` | The words it shows while people type its text. With it, the button is a command that takes typed text, such as `45`. |

A button is an action of the ⌘K menu when it has a `scope`, sits in the list or a peek, or is in a frame with no layout.
Anywhere else, it draws where the layout puts it.

- `button=press` names Return, with its `title` in the footer, or Return of the item or number its `parent` names.
- A button whose `parent` is a button is an action of its submenu. A button with children opens it and runs nothing.
- A button with `scope=spot` and `shortcut=cmd+n` makes something new, such as a note. While the search is empty, it is
  also the first item of the list, selected, so Return runs it.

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
confirm=Clearing all.
```

## Fields

A `field` draws a parameter that people change live. With no `action=`, each change runs the action of its id, with the
new value as `input.openspot.value`, as people type or drag.

| Key           | Is                                                                   |
| ------------- | -------------------------------------------------------------------- |
| `title`       | Its name.                                                            |
| `value`       | Its value. A `[choice]` takes one `value=` for each choice.          |
| `type`        | One of the [types](spot-toml.md#types), `text` by default.           |
| `variant`     | Its look; see below.                                                 |
| `min`, `max`  | The range of a slider, 0 and 100 by default.                         |
| `placeholder` | The words it shows while it's empty.                                 |
| `required`    | `true` keeps a form from sending while it's empty.                   |
| `readonly`    | `true` shows the value and takes no change.                          |
| `shake`       | `true` lets a `shortcut` field record a shake of the mouse.          |
| `action`      | What a change runs, as on an [item](#items).                         |
| `selectable`  | `true` lets people [select](#selected-blocks) it.                    |

A field draws a value of its type: one line for `text`, a number, an address for `url`, a day or a time for `date`, a
number of seconds for `duration`, a switch for `bool`, a file people choose for `file`, hidden words for `secret` and a
key to record for `shortcut`. A `choice` is a menu of its options with one chosen. It spins while it has none. A
`[choice]` shows its options as items, with any number chosen.

| `variant`   | Look                                                      |
| ----------- | --------------------------------------------------------- |
| `multiline` | Many lines of text.                                       |
| `slider`    | A number between `min` and `max`.                         |
| `search`    | Text that searches the items, its `placeholder` in the sheet's field, such as `Search or type minutes`. |
| `list`      | A `choice` as items.                                      |
| `swatches`  | A `choice` as colours.                                    |
| `tick`      | A `bool` as a checkbox.                                   |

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

An `option` is one choice of its `parent` field.

| Key      | Is                                                                        |
| -------- | ------------------------------------------------------------------------- |
| `title`  | Its words.                                                                |
| `value`  | What the field takes when it's chosen, its id by default.                 |
| `icon`   | An SF Symbol or an emoji.                                                 |
| `color`  | Its colour, which `swatches` draws.                                       |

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

A view is a block your SwiftUI file draws: `views = ["week.swift"]` makes the kind `week`. It takes any key, which the
file reads; see [Draw your own view](../further/views.md).

```ini
frame=

week=chart
class=h-16
value=3
value=1
value=2
```
