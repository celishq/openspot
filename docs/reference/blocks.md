# Blocks

A block is one part of the frame your spot prints, such as an `item` or a `button`. Each kind takes its own keys.
[Show a list](../show/a-list.md) and [Lay out a sheet](../show/a-layout.md) put them to use, and
[the protocol](protocol.md#lines) shows how to write the lines.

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

## Each kind owns its keys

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

The first block is [the head](#the-head). [Selected blocks](#selected-blocks) says what people can select and what a
press sends.

Every kind takes these keys:

| Key      | Value   | Default   | Is                                                 |
| -------- | ------- | --------- | -------------------------------------------------- |
| `parent` | an id   | the frame | The block it sits in.                              |
| `class`  | classes | none      | How it looks and where it shows; see [Classes](classes.md). |

#### Rules of every key

- Every other key belongs to the kinds whose table lists it, and means one thing.
- A colour is `#rrggbb`, `accent`, `good`, `warn` or `bad`.
- Openspot draws a kind it doesn't know as its title and detail, and skips a key; see
  [Versions](protocol.md#a-word-openspot-doesnt-know).
- In what `show` prints, no item, button, field or other block that draws has the id `show`, `command`, `search`,
  `every` or `schedule`, nor `drag` when an item has a `file`, or `openspot check` fails. Only a button has the id
  `press`. A field with `variant=search` may have any id.

## The head

The first block of an [answer](protocol.md#the-answer), `frame=` or `form=`, takes these keys.

| Key        | Value            | Default          | Is                                              |
| ---------- | ---------------- | ---------------- | ----------------------------------------------- |
| `title`    | text             | the spot's title | The title of the card, and of the sheet while it shows this answer. |
| `detail`   | text             | the spot's `detail` | The line under that title. Empty, as `detail=`, shows none. |
| `icon`     | an icon          | the spot's icon  | The icon of the sheet's header while the sheet shows this answer, and of the card while the action that prints it runs, where it breathes. |
| `class`    | classes          | none             | The classes of the whole sheet, which give the frame a layout. |
| `active`   | bool             | `false`          | `true` while your spot's thing is on, such as a timer. With no value, it is `true` while a program that your spot left running in the background runs. |
| `progress` | a number, 0 to 1 | none             | How much of the work is done.                   |
| `wait`     | text             | a spinner and Saving… | What Save says while your script reads what a form sent. |
| `rows`     | 1 to 4           | the card's size  | The height of the card, in rows, at the width of its [size](spot-toml.md#size). |
| `width`    | 4 to 16, or `full` | as wide as its content | How wide the sheet opens in a browser and in a float, in cells as wide as a small card, or as the whole window or screen. Once a person resizes the float, their size stays. |
| `sheet`    | a frame, repeated | none            | Another sheet of your spot, which Openspot keeps and shows at once when people open it; see [Sheets an answer carries](#sheets-an-answer-carries). |

- The card grows or shrinks when a frame changes `rows`. The cards under it move down, and the panel grows with them until
  it fills the screen, then scrolls. When it shrinks, the cards
  under it move up. No card leaves the panel.
- Arrange shows the card at its own size, with its title where more rows don't fit.
- A `frame=` with no `title`, `detail` or `icon` takes no room on the panel when no block follows it, or when each block
  that follows has the class `card:hidden`. Arrange shows the card as a dashed outline. See
  [Show the card only when it has something](../show/the-card.md#show-the-card-only-when-it-has-something).
- When a frame turns empty, with no block at all, while its sheet is open, the sheet closes.
- When several blocks show on the card or in the menu bar, the first one leads.

### Sheets an answer carries

When one read gives you the data of several sheets, such as the same figures for a day and for a week, print them all.
Each `sheet=` of the head is a whole frame as one value, which starts with `frame=` and its route:

```ini
frame=
title=Visits
sheet=frame=week\n\nitem=visits\ntitle=70 visits

button=week
title=7 days
action=route push week --replace
close=false

item=visits
title=12 visits
```

- `openspot route push week` then draws that sheet at the press. Openspot still runs `show` for it, and changes the sheet
  only where the new answer differs.
- When that run fails, the sheet stays as it is.
- An answer carries 16 sheets at most. A sheet with no route, or inside another carried sheet, is skipped.
- In JavaScript, `sheet` takes an array of the sheets, each an array of blocks:
  `{ frame: "", sheet: [[{ frame: "week" }, { item: "visits", title: "70 visits" }]] }`.
- An Openspot older than this key skips it, and the sheet waits for its `show`.

## Selected blocks

People select a block with the arrow keys or the pointer.

- `←` and `→` move along a row or a line of a grid, and `↑` and `↓` move between lines.
- An `item` is selectable unless it has `selectable=false` or sits in a [guide](#boxes).
- Another kind is selectable with `selectable=true`. It then takes `action`, `wait` and `close`, as an [item](#items)
  does.
- A selected block has a `⌘K` menu, and `⌘P` shows its [peek](#boxes).
- Return runs [what a press runs](#what-a-press-runs).
- A press sends back only the block's id, as `input.openspot.item`, and `input.openspot.item.data.<key>` for each
  `data.*` key of the block.
- A press of the card is the same as Return. A press of a `type=bool` field on the card flips it.

## Boxes

A `box` lays out its children in the order you print them.

| Key          | Value            | Default | Is                                                |
| ------------ | ---------------- | ------- | ------------------------------------------------- |
| `role`       | `list`, `peek`, `stack` or `guide` | none | What the box is, as below.           |
| `title`      | text             | none    | On a guide, its heading. On a group in a list, the title of its section. |
| `loading`    | `true`           | none    | On a group in a list, says that its items [still come](protocol.md#a-page-in-parts). |
| `detail`     | text             | none    | On a guide, the line under its heading.           |
| `recents`    | bool             | `true`  | On a list, `true` puts the last pressed first, and `false` keeps your order. |
| `hotkeys`    | `true`           | none    | On a list, keeps your order, and `⌘1` to `⌘9` press the first nine selectable blocks. The numbers show while `⌘` is held. An item that hides `press` takes none. |
| `peek`       | `true`           | none    | On a list, opens the selected item's peek with the sheet. `⌘P` still closes it. |
| `reorder`    | an action id     | none    | On a list, the [action that takes a moved item](#a-list-and-a-peek). |
| `select`     | `many`           | none    | On a list, lets people [select several items](#a-list-that-takes-a-selection) for one action. |
| `new`        | an action id     | none    | On a list, the [action that makes a new item](#a-list-and-a-peek). |
| `column.<key>` | text           | none    | On a list, the title of a [column](#a-list-with-columns). |
| `numbers`    | the key of a column, once for each | none | On a list, a column of numbers. |
| `sort`       | the key of a column | none | On a list, the column your spot sorted it by. |
| `pin`        | the key of a column | none | On a list, the column that stays in sight at the end. |
| `selectable` | bool             | `false` | `true` lets people [select](#selected-blocks) the box. |
| `action`     | a command        | none    | On a page of a stack, the `route push` Return runs. |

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

### A list and a peek

- `role=peek` makes the box the [peek](../show/peek.md) of its `parent`. A `parent` that names no selectable block is a
  fault of the frame.
- A `text` field that people type in takes a peek too. `⌘P` shows it beside the sheet while they type, and it follows
  each frame your spot prints.
- A peek takes `text`, `number`, `picture` and `box` blocks. It's 340 points wide and up to 380 tall by default, and people
  scroll to the rest. It keeps its place when your spot prints its item again.
- A frame holds one list at most, and a list alone gives the frame a layout.
- The arrow keys move among a list's selectable children, but a list makes no child selectable.
- With `class=grid grid-cols-4`, a list shows its children as tiles.
- A `box` inside a list is a group.
- A list with `reorder` keeps your order. While the search is empty, you drag an item by its row, or press `⌘↑` or `⌘↓` to move the selected one. The action gets the item in `input.openspot.item`, and the item it now stands next to in `input.openspot.before` or `input.openspot.after`. A moved item joins the group of that neighbor. An item with a `file` moves only by the keys, since a drag takes its file out. Save the order, and print it in the next frame. If the action fails, the item goes back.
- While the search is empty, a list with `new` starts with an item titled by that action, selected, so Return runs it.
  When the search finds nothing and the action takes text, that action takes the place of the pinned items, and Return
  runs it with the search as its first text input.

### A list that takes a selection

- With `select=many`, each item has a circle before its title, and Return or a click selects the item instead of pressing
  it. `⇧↑` and `⇧↓` select more, `⌘A` selects all that show, and Esc clears the selection. An item that is pinned or has
  `selectable=false` takes none, and neither does a grid.
- The `⌘K` menu offers the actions that no selected item `hides`. An action runs once, and gets each item's id as
  `input.openspot.items`, one line for each. In JavaScript, that is always an array. When it acts on only one item, it also
  gets `input.openspot.item` and its `data.<key>`, as any action does.
- With nothing selected, an action acts on the item with the focus. A right click on an item that isn't selected acts on
  that one alone.
- Items stay selected while a search hides them. An action that succeeds clears the items it got, and one that
  fails keeps them.

### A list with columns

- Each `column.<key>` is the title of a column, and an item's `data.<key>` is its text there. The columns show in the
  order you print them.
- Where at least four columns fit, or all when you print fewer, the list is a table: in a float and in a browser. Everywhere
  else, such as on the panel, each item is a plain one with its `title`, its `detail` and its first number.
- A table never hides a column. When they don't all fit, they move closer together, and then the table scrolls sideways. The
  first column stays in sight, and so does the one that `pin` names, which shows at the end.
- An item that repeats a `data.<key>` shows one line for each, such as a value for each day.
- An item with no `data.` key of a column shows its `title` across the table, such as an item that adds one.
- A table shows no `icon`, `badge` or `checked` of an item.
- A column in `numbers` lines up on the right.
- With `sort`, people sort the list by a press of a title, or by typing sort in the `⌘K` menu. `sort=total` says that you
  sorted it by `total`, `sort=-total` the other way, and `sort=` by no column. Openspot doesn't sort the items itself. It asks
  your spot again with [`input.openspot.sort`](protocol.md#inputs-of-show), and a list with `sort` keeps your order.
- Print the box in each answer that starts the list, also to `openspot.sheet.text`.
- A list in a `box`, or one with `class=grid`, is no table. An Openspot older than columns shows the plain items.

### A stack

- `role=stack` makes each child `box` a page of the card. The card shows one page at a time, with a dot for each page
  under it.
- While the card is selected, `←` and `→` turn the pages, and leave the stack at its first and last page for the next
  card. A swipe with two fingers and a click on a dot turn them too.
- A frame holds one stack, and a stack shows its first 20 pages.
- A page keeps its place when your spot prints the frame again, as long as its `box` keeps its id.
- A button, a key and a [`hint:`](classes.md#prefixes) block of a page work only while the page shows. A press of a
  button of the card sends the shown page's id as `input.openspot.item`, then the button's `data.<key>`.
- Return opens the sheet that the shown page's `action` pushes. A sheet that a page or its button pushes has your first
  sheet behind it when the stack has more than one page.
- On the sheet, a stack lays out its pages as a `box` does.

### A guide

- `role=guide` makes the box a page that says how to start: a large heading, a row for each `item` in it, any other
  blocks in it, then its buttons. [Show people how to start](../show/how-to-start.md) builds one.
- Openspot sets the sizes, the gaps and the colours, so the `frame=` needs no `class`. A `class` on the guide or on an
  item adds to them.
- An item shows its `icon`, its `title` and its `detail`. People can't select it or find it, and its other keys do
  nothing.
- With `class=card:hidden` on the guide, its rows and buttons take no room on the panel either.
- An Openspot older than the guide shows only its rows, as a list.

## Items

An `item` is one entry of a list. A press runs `press`, or its `action`.

| Key           | Value                                                | Default | Is                                    |
| ------------- | ---------------------------------------------------- | ------- | ------------------------------------- |
| `title`       | text                                                 | the id  | The first line.                       |
| `detail`      | text                                                 | none    | The line under the title.             |
| `icon`        | an SF Symbol, an emoji, a [logo](logos.md), an image file or a web image | none    | The icon before the title.            |
| `color`       | a colour                                             | none    | A dot on its icon.                    |
| `badge`       | an SF Symbol                                         | none    | A mark in the corner of the icon.     |
| `checked`     | bool                                                 | `false` | `true` shows a checkmark.             |
| `keywords`    | text, once for each word                             | none    | A word that finds it but doesn't show. |
| `pin`         | `top` or `bottom`                                    | none    | The edge it stays at while the rest scroll. |
| `loading`     | `true`                                               | none    | The item stands for one that [still comes](protocol.md#a-page-in-parts). |
| `hides`       | a button id, once for each                           | none    | A button of the `⌘K` menu it doesn't offer. |
| `file`        | a path that starts with `/`                          | none    | The file it stands for, which Tab hands on. A drag runs `drag`. |
| `url`, `text` | a URL, or text                                       | none    | The value it stands for, which Tab hands on with its title. Openspot works out its kind, such as a colour. |
| `text.file`   | a path                                               | none    | A file of the whole `text`, which Tab hands on in its place. |
| `app`         | a bundle ID                                          | none    | The app the value came from.          |
| `action`      | a word or a command                                  | `press` | What a press runs; see [below](#what-a-press-runs). |
| `wait`        | text                                                 | Loading…, after a moment | What it says while its press waits, such as Reading the page. When the press closed the panel, a toast says it after 3 seconds. |
| `close`       | bool or `done`                                       | `true`  | A press closes the panel at once. `false` keeps it open, and runs `show` again. `done` closes it when the press is done, unless it shows a [form](../act/forms.md) or pushes a page, and also holds for each button of the item that closes the panel. A press that shows a form or pushes a page needs `false` or `done`. |
| `placeholder` | text                                                 | none    | The name of the text it takes, such as Query. With it, [text after its name](#an-item-that-takes-text) in the search goes to its press. |
| `selectable`  | bool                                                 | `true`  | `false` keeps it from being [selected](#selected-blocks). An item of a [guide](#boxes) never is. |
| `selected`    | bool                                                 | `false` | `true` selects it, in place of the first item, when the list opens with no words typed. |
| `variant`     | `heading`                                            | none    | A small heading over the items after it: its icon and title. With an `action`, a press opens what they're from. A list with one needs `recents=false`. |
| `data.<key>`  | text                                                 | none    | Your own key, which a press sends back. |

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

With no peek of its own, an item's peek shows its whole `text`, the link and host of `url`, the image or thumbnail of
`file`, or the colour of `icon=#rrggbb`, with `title` and `detail` under it, on up to five lines each for a `url`
and on one line each for the others. A `.mov`, `.mp4` or `.m4v` plays muted on a loop once the peek is open, and `⌘K`
pauses it.

### An item that takes text

An item with a `placeholder` in the search takes the words typed after its name or its alias. Here, `docs open panel` shows
Docs with "open panel", and Return runs `open` with the item and `input.openspot.text=open panel`:

```ini
item=docs
title=Docs
action=open
placeholder=Query
close=done
```

- An alias goes first. A name goes below each item that matches all the words.
- The words before the text are whole words from the start of the title. Words that all start a word of the title are its
  name, not text.
- With no text after the name, a press sends no `text`, so your spot can ask for it in a [form](../act/forms.md). With
  `close=done`, the panel then stays open for the form, and closes after a press that needs none.
- An item whose `action` is a command of Openspot takes no text.

### What a press runs

On an item, a button or a field, `action=` says what a press runs:

- One word runs that action of your spot. [`[actions]`](spot-toml.md#actionsid) declares it.
- More words run one `openspot` command, without `openspot`, such as `action=route push detail/a --title Report`.
- Openspot splits the words by a shell's quotes and backslashes but runs no shell, so a pipe or a `$()` is only words.
- The command runs under your spot's uses, and your spot doesn't run.
- `action=run <binding>.<action>` runs an action of a spot you bind.
- `clipboard paste` reaches the app that was in front before the panel.
- The lines run in order. The first that fails stops the rest and shows its failure.
- With no `action=`, a selected button runs the action of its id. Any other selected block runs `press`, which needs no
  table in `spot.toml`.

## Text

A `text` is words. A class sets its font, such as `font-title` or `font-detail`.

| Key          | Value    | Default     | Is                                                |
| ------------ | -------- | ----------- | ------------------------------------------------- |
| `value`      | text     | none        | The words.                                        |
| `variant`    | `markdown` | plain words | Draws `value` as [Markdown](#markdown).         |
| `until`      | a time   | none        | An ISO 8601 time to [count down](#a-countdown) to, in place of `value`. Not with a `variant`. |
| `color`      | a colour | the theme's | Their colour.                                     |
| `selectable` | bool     | `false`     | `true` lets people [select](#selected-blocks) it. |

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

### Markdown

With `variant=markdown`, a `text` draws the Markdown in its `value` on a card, a sheet and a [peek](#a-list-and-a-peek):

```ini
frame=
class=gap-inner

text=today
variant=markdown
value=## Today\n\nCall **Anna** at noon\n\n- [ ] Book a table\n- [x] Send the invoice
```

- It draws headings, bold, italic, strikethrough, code, links, lists, tasks, quotes, tables and lines.
- Each line stays a line of its own, as you wrote it.
- It only shows. A link doesn't open, a task doesn't turn, and a picture shows as its name.
- Openspot sets the fonts, so a font class changes nothing.
- It draws the first 16,384 characters, up to the end of a line.
- As a row of a list, it shows its `value` as plain words.
- An Openspot older than the variant shows the `value` as you wrote it.

## Numbers

A `number` is one value, or the sum of its children.

| Key          | Value                             | Default                 | Is                                     |
| ------------ | --------------------------------- | ----------------------- | -------------------------------------- |
| `title`      | text                              | none                    | What the number counts.                |
| `detail`     | text                              | none                    | A line under a bar or a big ring's value, such as `2:10 left`. |
| `value`      | a number                          | the sum of its children | The value. A series takes one for each point, and `-` for a gap. |
| `max`        | a number                          | none                    | The value of a full ring or bar, which needs it unless it has two parts or more. |
| `until`      | a time                            | none                    | An ISO 8601 time to [count down](#a-countdown) to, in place of `value`. Not with a `variant`. |
| `unit`       | text                              | none                    | The unit, as in `84%`.                 |
| `display`    | text                              | none                    | Words in place of the value. Empty, it shows none. |
| `variant`    | `ring`, `bar`, `list` or `series` | words                   | A ring, a bar, its parts as items, or a bar for each point. |
| `add`        | a number, once for each point     | none                    | Points that a series adds after its last. |
| `keep`       | a number up to 600                | `60`                    | The most points a series holds.        |
| `color`      | a colour                          | none                    | The colour a part draws its share in.  |
| `selectable` | bool                              | `false`                 | `true` lets people [select](#selected-blocks) it. |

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

A ring, a bar or a list also splits into parts with no child: give one `value=`, and one `color=`, for each part.

### A countdown

A `text` or a `number` with `until` shows the time left, such as `3:42` or `1:03:42`, and Openspot counts it down each second
while it shows, so your spot runs nothing. Its last minute shows in the warning colour, and it stops at `0:00`.

```ini
frame=
active=true

number=tea
class=card:flex menubar:flex
title=Tea
until=2026-11-24T09:25:00+01:00
```

- A still picture, such as a tile of the Hub, shows the time of its end instead.
- In the menu bar, a number shows its `title` before the time.
- To act at the end, add a [timer](commands-keep.md#timer-add) for the same time.

## Pictures

A `picture` is an image that fills its space. A web image, here or as an icon, shows only when your spot may
[reach its site](sandbox.md#what-a-spot-can-reach).

| Key          | Value                                                           | Default | Is                                                |
| ------------ | --------------------------------------------------------------- | ------- | ------------------------------------------------- |
| `value`      | an SF Symbol, an emoji, a [logo](logos.md), an image file, a web image or `#rrggbb` | none    | The image.                                        |
| `selectable` | bool                                                            | `false` | `true` lets people [select](#selected-blocks) it. |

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

With a colour class, such as `text-accent`, the picture fits at the left and takes that colour. An SVG paints only each
`currentColor` in it, and any other image shows its shape.

## Buttons

A `button` is a verb people press. [`[actions]`](spot-toml.md#actionsid) declares the action of its id.

| Key           | Value                                   | Default              | Is                                  |
| ------------- | --------------------------------------- | -------------------- | ----------------------------------- |
| `title`       | text                                    | none                 | Its words.                          |
| `icon`        | an SF Symbol, an emoji, a [logo](logos.md) or an image file | none                 | Its icon.                           |
| `action`      | a word or a command                     | the action of its id | [What a press runs](#what-a-press-runs). |
| `wait`        | text                                    | none                 | What it says while its press waits, in the sheet's foot when it acts on no item, or in a toast after 3 seconds when the press closed the panel. |
| `close`       | bool                                    | `true`               | A press closes the panel at once. `false` keeps it open, as a press that shows a [form](../act/forms.md) or pushes a page needs. Without it, the `close` of the action in your `spot.toml` counts. |
| `shortcut`    | a key, such as `cmd+r`                  | none                 | Its key: `cmd` or `shift` with a letter, a digit, `return`, `backspace` or a comma, or `escape`. |
| `scope`       | `item` or `spot`                        | none                 | The `⌘K` menu it joins: the selected block's or the spot's. |
| `confirm`     | text                                    | none                 | What the toast says while a press waits; see [Confirm](spot-toml.md#confirm). |
| `placeholder` | text                                    | none                 | The words it shows while people type its text. With it, the button is a command that takes typed text, such as `45`. |
| `pin`         | `bottom`                                | none                 | On a button with `scope=spot`, shows it at the sheet's foot too. |
| `destructive` | bool                                    | `false`              | `true` shows its words in red. |
| `data.<key>`  | text                                    | none                 | Your own key, which a press sends to its action after the data of the selected item. |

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

#### Where a button shows

- On a card, `shortcut=cmd+return`, `shortcut=backspace` and `shortcut=cmd+1` to `cmd+9` take the key while the card is
  selected. Return still opens the card, so no button takes Return alone. The key
  of a selected card goes before the same key that people gave a spot in the panel.
- On a card, a button with `grow` or a fill, such as `bg-accent`, fills its room and shows its key while the card is
  selected. Any other button is a chip, and the hint names its key.
- In a sheet, a button whose `parent` is an item and that fills, with `grow` or a fill, shows in a row at the sheet's
  foot while its item is selected. `↓` from the last item reaches it, and Return presses the selected one. A press sends
  the button's own `data.*`, so give it what names its item. Return on the item still runs the item's `action`.
- A button is an action of the `⌘K` menu when it has a `scope`, sits in the list or a peek, or is in a frame with no
  layout. Anywhere else, it draws where the layout puts it.
- A button with `scope=spot` and `pin=bottom` also stands at the foot of the sheet, under the list. `↓` from the last item
  reaches it. Openspot never selects it by itself.
- `button=press` names Return, with its `title` in the footer, or Return of the item or number its `parent` names.
- In a `form=`, a button whose id is the form's action gives Save its `title`, such as `Copy Command`. `⌘` Return still
  sends the form. With `close=true`, the panel closes as the form is sent, so a paste goes to the app in front. The action
  then can't answer with a form.
- With `confirm`, the action gets the values the button had at the press, also when a new frame changes them during the
  wait.
- A button whose `parent` is a button is an action of its submenu. A button with children opens it and runs nothing.

## Fields

A `field` draws a parameter that people change live.

| Key           | Value                        | Default              | Is                                                  |
| ------------- | ---------------------------- | -------------------- | --------------------------------------------------- |
| `title`       | text                         | none                 | Its name.                                           |
| `value`       | a value of its type          | none                 | Its value. A `[choice]` takes one for each choice.  |
| `type`        | a [type](spot-toml.md#types) | `text`               | What it holds.                                      |
| `variant`     | a look                       | none                 | One of the [looks of its type](#the-looks-of-a-type). |
| `min`, `max`  | a number                     | `0` and `100`        | The range of a slider.                              |
| `placeholder` | text                         | none                 | The words it shows while it's empty.                |
| `required`    | bool                         | `false`              | `true` keeps a form from sending while it's empty.  |
| `readonly`    | bool                         | `false`              | `true` shows the value and takes no change.         |
| `caret`       | a line number, from 1        | the end of the text  | On a `multiline` text, the line at whose end the caret starts when the sheet opens. |
| `shake`       | bool                         | `false`              | `true` lets a `shortcut` field record a shake of the mouse. |
| `action`      | a word or a command          | the action of its id | What a change runs, as [a press](#what-a-press-runs). |
| `selectable`  | bool                         | `false`              | `true` lets people [select](#selected-blocks) it.   |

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

#### How a change runs, and Return in a form

- Each change runs `action` as people type or drag, with the new value as `input.openspot.value`. Text waits for a short
  pause in the typing, and goes at once when the sheet closes.
- The answer to a change, and the page drawn again after it, keep the text of the field that people type in, so a
  script needn't keep it.
- In a form, Return acts on the part in focus: it moves on from a field, opens a menu, flips a switch, or saves on Save.
  `⌘` Return saves from any part. A form of one field saves on Return, and the arrow keys move between parts.

### Take a file

In a form, a `field` with `type=file` lets people choose, paste or drop a file, and `type=[file]` several. A script on the Mac gets the path of
each. For a spot on a server, Openspot sends the file first, and the server gives the spot its name, size and type.

```ini
form=attach
title=Attach a receipt

field=receipt
type=file
title=Receipt
required=true
```

### Edit a text file

A `field` with `type=file` and `variant=multiline` shows the text of the file whose whole path is its `value`, and
Openspot reads and saves the file itself. So a file of several MB opens and types as fast as a short one, since your
script never gets its text.

```ini
frame=
class=gap-inner

field=notes
type=file
variant=multiline
action=saved
placeholder=Write anything
value=/Users/anna/Notes/notes.md
```

- The file is in the data folder of your spot, or one that people let it [write](sandbox.md#what-a-spot-can-reach), such
  as the file of a setting. Openspot shows any other file as out of reach, and never writes it.
- It's saved after a short pause in the typing, and as the sheet closes. Then `action` runs with the path as
  `input.openspot.value`. A file that isn't there is made with the first words.
- A change by your script or by another app shows at once, and the text that people type meanwhile stays. When both change
  the same words, the typed ones win, and Openspot keeps the other version in `conflicts` of the data folder, which
  holds the newest 14, and says so in a notification that opens it.
- It takes UTF-8 text of up to 32 MB.

### The looks of a type

| Type       | Draws                                    | With a `variant`                                              |
| ---------- | ---------------------------------------- | ------------------------------------------------------------- |
| `text`     | One line.                                | `multiline`: many lines. `search`: text that searches the items, with its `placeholder` in the sheet's field, which is always at the top. |
| `number`   | A number.                                | `slider`: a slider from `min` to `max`.                       |
| `url`      | An address.                              |                                                               |
| `date`     | A day or a time.                         |                                                               |
| `duration` | A number of seconds.                     |                                                               |
| `bool`     | A switch.                                | `tick`: a checkbox.                                           |
| `file`     | A file people choose.                    | `multiline`: [the text of the file](#edit-a-text-file), to edit. |
| `secret`   | Hidden words.                            |                                                               |
| `shortcut` | A key to record.                         |                                                               |
| `choice`   | A menu of its options, or a spinner while it has none. | `list`: items. `swatches`: colours.             |
| `[choice]` | Its options as items, any number chosen. |                                                               |

## Options

An `option` is one choice of its `parent` field.

| Key     | Value                    | Default | Is                                     |
| ------- | ------------------------ | ------- | -------------------------------------- |
| `title` | text                     | none    | Its words.                             |
| `value` | text                     | the id  | What the field takes when it's chosen. |
| `icon`  | an SF Symbol or an emoji | none    | Its icon.                              |
| `color` | a colour                 | none    | Its colour, which `swatches` draws.    |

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

The file holds one `struct SpotView` with `let spot: SpotInput`, and no code at the top level.

#### What a view reads

| Member                                                 | Is                                                                     |
| ------------------------------------------------------ | ---------------------------------------------------------------------- |
| `spot["key"]`, `spot.all("key")`                       | The last value of a key of the view's block, and each value.          |
| `spot.send(value)`                                     | Runs the action of the block's id, such as `cups.sh chart`, with `value` as `input.openspot.value`. `[actions]` declares it. |
| `spot.answers`                                         | A count that changes each time an answer of your script reaches the view. |
| `spot.isShown`                                         | Whether the view shows now. Move only while it's true.                 |
| `spot.isOnSolid`                                       | Whether its card is solid, as while it runs. `spot.ink` then turns to the ink on solid. |
| `spot.close()`                                         | Closes the sheet, float or window the view is in.                      |
| `spot.size`, `spot.card`                               | The size of the view's room, and the size of its card, such as `.wide`. |
| `spot.accent`, `spot.ink`, `spot.secondary`            | The accent, the colour of words, and the opacity of a second line.     |
| `spot.inset`, `spot.corner`, `spot.font`               | The space a card keeps inside its edge, its corner, and its fonts.     |
| `spot.theme`                                           | Every value of the theme, such as `spot.theme.color.good`.             |
| `spot.items`, `spot.selection`                         | Each item of the frame, and the id of the selected one.                |
| `spot.media(path)`, `spot.media(name)`                 | An image or a video of your spot's folder, or the [live media](commands-show.md#media-play) of a name, which fits its room. |
| `spot.loop(period:fill:path:)`, `spot.loop(period:stroke:width:path:)` | A shape that moves in a loop, drawn by macOS while the view shows. |
| `spot.tip(text)`, `spot.tipDelay`                      | A tip that shows on hover, and how long it waits.                      |
| `spot.columnGap`, `spot.rowGap`, `spot.columns`        | The gaps between cards, and how many columns a window holds.           |
| `SpotMetric(spot, value:, detail:, mark:, onSolid:)`   | A big number with its detail and an SF Symbol, laid out for the card's size. |

#### What a view may not do

A view fails to build when it:

- imports a module other than SwiftUI, Foundation, Observation or CoreGraphics
- reads or writes a file, such as with `FileManager` or `contentsOf`
- reaches a site, opens a link or a window, or uses the clipboard, such as with `URLSession`, `Link` or `openURL`
- starts a program, or reads the settings or the notifications of another app
- touches memory directly, such as with `unsafeBitCast` or `withUnsafeBytes`, or calls a function by its name, such as
  with `dlsym` or `@_silgen_name`

To show a picture, have your spot print it as base64 and make an `NSImage(data:)` of it.
