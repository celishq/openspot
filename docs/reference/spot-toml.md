# spot.toml

`spot.toml` describes your spot: its program, its name, what it may use, and what it offers. This page lists every key
it takes. [Your first spot](../first-spot.md) writes one.

Here is a spot that uses most parts of the file:

```toml
main = "water.sh"
title = "Water"
icon = "drop"

[uses]
timer = "Reminds you to drink."

[settings]
goal = { type = "number", default = 8, title = "Glasses a day" }

[actions.drink]
title = "Drink a glass"
inputs.glasses = { type = "number", default = 1 }
outputs.total = "number"

[on]
every = 60
```

Each part has its own section below:

| Part                              | Holds                                     |
| --------------------------------- | ----------------------------------------- |
| [Keys](#keys)                     | The program, the name and the look.       |
| [`[uses]`](#uses)                 | The commands of Openspot it may call.     |
| [`[settings]`](#settings)         | The choices people make for it.           |
| [`[actions.<id>]`](#actionsid)    | What it does when people ask.             |
| [`[bindings]`](#bindings)         | The other spots it calls or hears.        |
| [`[events.<name>]`](#eventsname)  | The events it sends.                      |
| [`[on]`](#on)                     | When it runs on its own.                  |

To check the file in your editor, point it at the JSON Schema that `openspot schema` prints. Openspot skips a key it
doesn't know; see [Versions](protocol.md#versions).

## The folder

A spot is a folder in `~/.config/openspot/spots`, such as `ports.spot`. It holds `spot.toml` and the program that
`main` names.

It may also hold:

- `readme.md`, the spot's page in the Store.
- `samples/`, the pictures of that page.

[Show it in the Store](../build-and-check-a-spot.md#show-it-in-the-store) explains both. The spot's id is its
[`id`](#id) key, or else the folder's name without `.spot`.

Each part has a limit:

- `spot.toml` holds 64 KB at most.
- The folder holds 64 MB at most.
- A share holds 25 MB at most. It sends every file except hidden ones and `tests/`; see
  [Share your spot](../further/share.md).

## Keys

These keys go at the top of the file, before the first table. Only `main` is required.

### main

Text. Required.

The program that runs, such as `"ports.sh"`. See [The program](#the-program).

### title

Text. Default: the folder's name.

The spot's name, on its card and in the search.

### icon

Text. Default: none.

An SF Symbol, an emoji, an image file of the folder, or a colour as `#rrggbb`. Openspot draws it as a square.

### detail

Text. Default: none.

The line under the title.

### size

Text. Default: `"wide"`.

The card's first size. People change it in Arrange.

- `"small"` is one cell.
- `"wide"` is two cells side by side.
- `"square"` is two by two.
- `"strip"` is four in a row.
- `"large"` is four by two.

### keywords

List of text. Default: none.

More words that find the spot in the panel's search.

### places

List of text. Default: `["card"]`.

The places people can turn on. Each place is one of these:

- `"card"` gives the spot a card. The card stays off the panel until people add it in Arrange.
- `"search"` puts the items of `show` in the panel's search; see [Answer as people type](../react/typing.md). With
  `"search"` alone, the search shows the items but not the spot.
- `"menubar"` puts the spot in the menu bar. It starts off until people turn it on.

People can take the spot out of each place in Settings. They also choose where its sheet shows: in the panel, in a
window, or in a float. [Places](../../SPOTS.md#places) shows every place a spot can show in.

A spot with no `"card"` isn't in Arrange. The search then finds it by name only when it has an action with a `title`.

A spot also has no card, whatever `places` says, when all of these are true:

- It hears no event.
- It runs no `every`.
- It answers only through `search = true`, or shows each titled action only in the `⌘K` menus of other spots.

### stay

Bool. Default: `false`.

`true` keeps the program running, and it gets each word on stdin; see [Keep your spot running](../further/staying.md).
A `.js` spot can't stay, and neither can a spot with `files`.

### files

List of text. Default: none.

The only folders the spot writes to outside its data folder. Each starts with `/` or `~`. See
[Write only to some folders](../remember/settings.md#write-only-to-some-folders).

### build

Text. Default: none.

The command line that makes `main`, such as `"make"`. See [The program](#the-program).

### views

List of text. Default: none.

The SwiftUI files that draw your own kinds of block. `["week.swift"]` makes the kind `week`. See
[Draw your own view](../further/views.md).

### state

Text. Default: none.

`"draft"` while you build the spot. A draft loads for `openspot check`, `openspot render` and `openspot spot run`, but
it shows nowhere and runs nothing on its own. `openspot spot open` refuses it. Remove the key when the spot works.

### id

Text. Default: the folder's name.

Openspot writes it on the first share. It stays the same when you rename the folder; see [The .spot file](spot-file.md).

### protocol

Number. Default: `1`.

The version of the protocol the spot speaks. Openspot refuses a newer major version and asks people to update.

### Names

A name you give, such as of an action, a binding, an event, a setting or a view, holds no dot and no space. It can't
be a [reserved word](#reserved-words).

## The program

`main` names the program, and Openspot runs it in one of two ways:

- A `.js` file runs inside Openspot; see [Write it in JavaScript](../further/javascript.md).
- Any other program runs as the Mac runs it: a script with `#!`, or a binary.

Openspot compiles no language. A compiled spot names the command that makes its program in `build`:

```toml
main = "ports"
build = "make"
```

`/bin/sh` runs that command in the spot's folder. `openspot spot build` and `openspot check spots` run it when a file of
the folder is newer than the program. A load never runs it, so build after each change:

```sh
openspot spot build ports
```

A share ships the built program, so a Mac with no developer tools runs it. Keep these in mind:

- The program must be a universal binary, for Apple silicon and Intel, or the share fails.
- A share also holds the source of the program and of each view. `openspot check spots` fails without it.
- A fork runs the same `build`.
- Openspot builds each view itself.

## [uses]

`[uses]` lists the [commands](commands.md) of Openspot that your spot may call. Each key is one use, and its value says
why, in your words:

```toml
[uses]
timer = "Reminds you at the time you pick."
```

People see each use and its words when they add your spot. Openspot also shows the words when it asks people for the
macOS permission that the use needs.

| Use           | Lets your spot                                                 |
| ------------- | -------------------------------------------------------------- |
| `app`         | Quit or update Openspot, and change its theme, keys or menu bar. |
| `spots`       | Add, remove, change and run other spots, and read their logs, timelines and settings. |
| `screen`      | Take a screenshot or a recording.                              |
| `windows`     | Read and move the windows of other apps.                       |
| `color`       | Pick a colour on the screen.                                   |
| `clipboard`   | Copy to and read the clipboard.                                |
| `paste`       | Type the clipboard into the front app.                         |
| `calendar`    | Read and add calendar entries.                                 |
| `reminders`   | Read, add and tick reminders.                                  |
| `power`       | Keep the Mac awake with its lid closed.                        |
| `timer`       | Add, list and remove its timers.                               |
| `timeline`    | Keep and read its [timeline](../remember/timeline.md).         |
| `attachment`  | Put an attachment in the panel's field; see [Attach what people work on](../connect/attachments.md). |
| `context`     | Read the front tab, the files selected in Finder, and the selected text. |
| `browser`     | Open a page, and close a browser's front tab.                  |
| `network`     | Reach the network.                                             |
| `full-access` | Run outside the sandbox.                                       |

A program of the Mac, such as `open <url>`, needs no use. [What macOS gives Openspot](../../TRUST.md#what-macos-gives-openspot)
lists the permission each use needs, and [The sandbox](../../TRUST.md#the-sandbox) says what `network` and `files`
open.

### The commands of each use

Each use opens these calls of the `openspot` command:

- `app`: `app quit` and `app restart`; `update check` and `update install`; each call of `theme` but `theme list`;
  `panel open`, `close`, `reset`, `type`, `key` and `press`; and `setting set` of `menubar`, `window`, `open`, `float`,
  `key.<action>` or of the spot `openspot`.
- `spots`: `spot add`, `remove`, `allow`, `edit`, `prompt`, `share`, `delete`, `new`, `build`, `run`, `log` and
  `publish`; `access grant`; `store list`, `get`, `update`, `revert`, `add`, `remove` and `folders`; `setting list`;
  and `setting get`, `set` or `change` of another spot. It also opens `timeline list` of another spot, or of every spot.
- `screen`: `screen sources`, `screen shot` and `screen record`.
- `windows`: `window frame` and `window move`.
- `color`: `color pick`.
- `clipboard`: `clipboard copy` and `clipboard read`.
- `paste`: `clipboard paste`.
- `calendar`: each call of `calendar`.
- `reminders`: each call of `reminders`.
- `power`: `power lid-closed`.
- `timer`: each call of `timer`.
- `timeline`: each call of `timeline` on its own timeline, but `keep`, `pause` and `resume`, which only people make.
- `attachment`: `attachment add`.
- `context`: `front app`, `browser tab`, `browser tabs`, `selection read`, `access list` and `access ask`.
- `browser`: `browser open` and `browser close`.
- `network` and `full-access` open no call.

Some uses also change when your spot runs or what it reaches:

- With `timeline`, your spot hears the events of its `[on]` also while the panel is closed.
- With `attachment`, your spot runs when the panel opens, to put a value in the field. It stays off the panel unless it
  has a sheet.
- A read of `context` from `show` never asks macOS for permission. It fails while Openspot doesn't have it yet.
- `browser open` and `browser close` ask macOS for the Automation permission of the browser, as a read of its tabs
  does.
- `network` reaches the network. A fetch reads 32 MB at most.
- `full-access` runs the spot outside the sandbox, with each permission people gave Openspot. The Store warns people
  before they install such a spot.

`account` is a use of the app's own spots only; see [The account](../../TRUST.md#the-account).

### A call with no use

A call whose use `spot.toml` doesn't name fails. Openspot tells people once a day for each spot and use. Until they
allow it, the spot shows Needs permission in Settings; see
[Let a spot use what it was refused](../../TRUST.md#let-a-spot-use-what-it-was-refused).

`openspot check spots` can't find such a call, because only a run shows it. `openspot spot stats` lists each one.

`openspot check spots` fails on a use it doesn't know, and the app refuses a spot that lists one.

### Who may call

Only your own processes can reach the API. Openspot knows which spot makes each call by [the link](protocol.md#the-link),
not by the variables of the process.

A button of a [peek](../show/peek.md) runs its `action=` as one `openspot` command, with the uses of the spot whose
sheet shows it. It starts no shell. When the Timeline keeps a peek, it still shows its spot's words after that spot is
gone, but it drops each button that would run the spot.

A secret setting is read only by its own spot, with `setting get`, and changed only from its row in Settings:

- For another spot or Terminal, `setting get` prints `•••`, `setting list` prints `set`, and `setting set` fails.
- Openspot keeps the secret in the Keychain, under the spot's id and the setting's key, never in the config.
- It removes the secret with the spot.

## Types

Each setting, input, output, value of an event and [field](blocks.md#fields) takes one of these types:

| Type         | A value is                                         |
| ------------ | -------------------------------------------------- |
| `text`       | Any text.                                          |
| `number`     | A number, such as `4` or `2.5`.                    |
| `url`        | An address with a scheme, such as `https://example.com`. |
| `date`       | An ISO 8601 day or time, such as `2026-11-22T09:00:00Z`. |
| `duration`   | A number of seconds, 0 or more.                    |
| `bool`       | `true` or `false`.                                 |
| `choice`     | One of its `options`.                              |
| `file`       | A path that starts with `/`.                       |
| `secret`     | Words kept in the Keychain, 8 characters or more.  |
| `shortcut`   | A key with modifiers, such as `cmd+shift+k`.       |
| `attachment` | A link, words or files; see [Take any kind](../connect/attachments.md#take-any-kind). |

A type in brackets is a list, such as `[file]` or `[choice]`. Each value is one line, with the key repeated.

## [settings]

Each setting is one choice people make in your spot's Settings. Write it as a type alone or as a table:

```toml
[settings]
city = "text"
goal = { type = "number", default = 8, title = "Glasses a day" }
```

A setting's table takes these keys:

| Key           | Is                                                          |
| ------------- | ----------------------------------------------------------- |
| `type`        | Required. One of the [types](#types), but not `attachment`. |
| `title`       | The words of its row. Default: its name, capitalised.       |
| `description` | What it's for.                                              |
| `icon`        | The icon of its row.                                        |
| `default`     | Its value until people choose one. Not for a list.          |
| `options`     | The values of a `choice`. A `choice` needs one at least.    |

A setting's name holds no space and isn't a [reserved word](#reserved-words).

## [actions.\<id\>]

Each action is one table, named by its id. When something runs it, Openspot runs `<program> <id>` with its inputs.
The caller waits for the outputs, a failure, or exit code 4 when people close what the action shows.

An action with no keys is one line:

```toml
[actions.trash]
```

Each word that a press runs needs a table here, or `openspot check spots` fails:

- the `action=` of a button, a field or an item;
- the id of a button or a field with no `action=`;
- each `spot.send` of a view.

`press` needs no table.

### title

Text. Default: none.

The words people run the action by. An action with no title runs only from a button, a view, a timer or another spot.

### detail

Text. Default: none.

A line under the title, in the `⌘K` menu, the search and `openspot spot actions`.

### icon

Text. Default: the spot's icon.

### inputs.\<name\>

A type or an [input](#an-input) table. Default: none.

A value the action takes. [Ask for details in a form](../act/forms.md) shows how people fill it in.

### outputs.\<name\>

A type or an [input](#an-input) table. Default: none.

A value the action gives back, as a key of its [`out=` answer](protocol.md#the-answer).

### close

Bool. Default: `true`.

`false` keeps the panel open after the action runs.

### confirm

Text. Default: none.

The words of a toast that waits before the action runs. A press shows a toast of its words, such as `Deleting the link.`, and a
ring that empties over the Time to undo people set, 10 seconds by default. Then the action runs.

To undo the press, people click the toast or press `⌥⌘O`. Write the words as what will happen.

A run by `openspot spot run` or by another spot doesn't wait. A quit during the wait drops the run.

### dry-run

Bool. Default: `false`.

`true` runs the action first as a read, with `input.openspot.dry-run=true`, and prints what it would do.
People see it, and Return runs the action for real. An agent asks for a dry run with `--dry-run`:

```sh
openspot spot run cleanup purge --dry-run
```

Give it only to an act that can't be undone, such as `rm`. An act that can be undone, such as a move to the Trash,
just happens and names what it moved.

### takes

List of text. Default: none.

The kinds of file that a `[file]` input takes, such as `["png"]`, `["folder"]` or `["*"]`. See
[How it takes it](../connect/attachments.md#how-it-takes-it).

### offers

List of text. Default: none.

`["attachments"]` shows the action only for an attachment. See [Offer an action](../connect/attachments.md#offer-an-action).

### uses

Table. Default: none.

The [uses](#uses) that only this action needs, such as `{ paste = "Types the date." }`. The spot opens without them,
and only this action waits for people to allow them.

### Return on a sheet

When a spot has a sheet and one action, Return runs that action only when it closes the panel.

## An input

An input, an output, or a value of an event takes a type alone, such as `url = "url"`, or a table with these keys:

| Key           | Is                                                            |
| ------------- | ------------------------------------------------------------- |
| `type`        | Required. One of the [types](#types).                         |
| `required`    | `true` when it can't be empty. Default: `false`.              |
| `default`     | Its value when it's given none. Not for a list.               |
| `description` | What it is. A form shows it as the placeholder.               |
| `options`     | The values of a `choice`. A `choice` needs one at least.      |
| `pattern`     | A regular expression that each value matches. Only for `url` and `text`. |

## [bindings]

A binding names one spot that your spot calls or hears:

```toml
[bindings]
picker = { spot = "reminders" }
```

Your spot then runs `picker.<action>` and hears `picker.<event>`. It reaches no spot it doesn't bind. See
[Talk to other spots](../connect/other-spots.md).

A spot bound as `history` opens on `⌘Y` in place of the Timeline, such as
`history = { spot = "clipboard-history" }`.

A binding's name holds no space and no dot, and isn't a [reserved word](#reserved-words). Otherwise
`openspot check spots` fails.

## [events.\<name\>]

Each table is one event your spot sends with `openspot emit`:

```toml
[events.streak]
days = "number"
```

Each key is one value of the event, with a type or an [input](#an-input) table. The event's name holds no space and no
dot.

## [on]

`[on]` says when Openspot runs your spot on its own. Each key is off until you set it:

```toml
[on]
every = 60
"openspot.power.change" = true
```

Each key runs the word of the same name in [Words Openspot calls](#words-openspot-calls), or `show` where that table
says so.

| Key                            | Runs                                                       |
| ------------------------------ | ---------------------------------------------------------- |
| `every = 60`                   | Again and again while the spot shows, each so many seconds. |
| `schedule = ["0 9 * * 1-5"]`   | At each cron line, shown or not.                           |
| `command = ["hex"]`            | When people type `/hex` in the panel's search.             |
| `search = true`                | As people type in the panel's search; see [Answer as people type](../react/typing.md). |
| `"openspot.<event>" = true`    | When Openspot sends the event.                             |
| `"<binding>.<event>" = true`   | When a spot you bind sends the event.                      |

Some events take a value in place of `true`:

- A regex, such as `"openspot.power.change" = "^battery$"`, runs only when the event's value matches.
- `"openspot.attachment.pick"` takes a regex of the front app's bundle ID, or `"browsers"`; see
  [Give a value](../connect/attachments.md#give-a-value).
- `"openspot.cache.<name>"` takes an age, such as `"1d"`; see [Keep a copy that goes old](../remember/cache.md).
- `"openspot.calendar.change"` and `"openspot.reminders.change"` take `{ days = 30 }`, how many days ahead your spot
  reads, where day 1 is today. `true` means 14 days. Openspot watches the most days that any spot names.

## Words Openspot calls

Openspot runs your program with a word, such as `ports.sh press`. Each word runs in one of two modes:

- A **read** prints a frame and changes nothing. A [command that changes the Mac](../../app/Help/commands.md#the-commands-that-fail-in-a-read)
  fails in it.
- An **act** may change the Mac, and the Timeline keeps it.

An event that runs `show` is a read, and an event with a handler of its own is an act.
[What each word gets](protocol.md#what-each-word-gets) lists the inputs of each word.

| Word                        | Mode | When it comes |
| --------------------------- | ---- | ------------- |
| `show`                      | read | When Openspot needs what the spot shows, and on each event that runs it. |
| `openspot.panel.open`       | read | Runs `show` at each open of the panel, and once at start. |
| `openspot.sheet.open`       | read | Runs `show` at each open of your sheet. |
| `openspot.spot.want`        | read | Runs `show` when a card or the search first shows your spot in an open. |
| `search`                    | read | As people type in the panel's search. |
| `every`                     | read | Each `every` seconds while your spot shows. |
| `openspot.sheet.text`       | read | At each change of your sheet's search text. |
| `openspot.sheet.more`       | read | When people scroll near the end of your sheet's list. |
| `openspot.cache.<name>`     | read | When a read finds the cache missing or old. |
| `openspot.attachment.pick`  | read | When Tab first picks your source's attachment in an open. |
| `<action>`, dry-run         | read | Before an action with `dry-run = true` runs for real. |
| `press`                     | act  | At a press of a selected block with no `action=`. |
| `drag`                      | act  | When people drag out items that have a `file`. |
| `command`                   | act  | At `/<word>` in the panel's search. |
| `schedule`                  | act  | At each cron line. |
| `<action>`                  | act  | When people, a button, a field, an item, a view, a timer or another spot run it. |
| `openspot.setting.change`   | act  | At `openspot setting change <name>`, for a setting not `secret` and with no `options`. |
| `openspot.clipboard.change` | act  | When the clipboard changes. |
| `openspot.app.front`        | act  | When another app comes to the front. |
| `openspot.app.update`       | act  | When Openspot has downloaded an update. |
| `openspot.app.launch`       | act  | Once when Openspot starts. |
| `openspot.access.change`    | act  | When a macOS permission turns on or off, once Openspot has read it before. |
| `openspot.spot.install`     | act  | Once after an install; see [After an install](#after-an-install). |
| `openspot.screen.wake`      | act  | When the screen wakes. |
| `openspot.system.load`      | act  | Every 5 seconds by default. |
| `openspot.power.change`     | act  | When the power source or the battery's percent changes. |
| `openspot.disk.mount`       | act  | When a disk mounts. |
| `openspot.device.connect`   | act  | When a USB device connects. |
| `openspot.calendar.change`  | act  | When a calendar entry from yesterday through your days changes. |
| `openspot.reminders.change` | act  | When a reminder due through your days, or done since yesterday, changes. |
| `<binding>.<event>`         | act  | When a spot you bind sends the event. |

### When an event reaches your spot

An event of the Mac reaches your spot only while it shows. These always come:

- `openspot.app.launch`, `openspot.app.update` and `openspot.spot.install`;
- an event of a spot you bind;
- every event, for a spot with the use `timeline`.

### What a reaction may do

A reaction may call the actions of a spot it binds, run the commands its uses allow, and write its own data.

It opens a sheet or a form only when an act of a person started its chain, such as an install or a press in another
spot. A reaction to the Mac, a timer or a schedule runs the [`notify` command](commands.md#a-notification) instead. See
[What a reaction may do](../react/mac-events.md#what-a-reaction-may-do).

### After an install

`openspot.spot.install` comes once when people install your spot from the Store, a `.spot` file or an `openspot://`
link. It comes after Openspot puts the spot on top of the panel and selects its card.

`openspot spot add`, New spot and the spots of a first launch don't send it.

A sheet or a window opens only when the handler runs `openspot spot open`, with any id. A sheet or a form already open
in the panel stays, and the panel then doesn't open on your spot. See
[Set up after an install](../remember/settings.md#set-up-after-an-install).

## Reserved words

Your spot's actions, bindings, events and settings can't take these words, or `openspot check spots` fails:

- **Words without a dot:** `show`, `press`, `search`, `every`, `schedule`, `drag` and `command`. They're the only
  words of Openspot without one.
- **The prefix `openspot`:** each other word Openspot calls starts with `openspot.`, and a later version adds words only
  there.
- **Keys of the input:** `openspot`, which holds each input Openspot adds, and `data`, which holds your keys on an item.
- **Names of settings:** `icon`, `menubar`, `attachment`, `menu`, `open`, `float`, `search`, `panel`, `tray`, `window`,
  `files`, any `key.<action>`, and each of Openspot's own settings, such as `slow`.

## The app's own keys

A few keys work only in Openspot's own spots: `edits`, `starts` and `[scripts.<name>]`, and `offers`, `shortcut` and
`when` in an action. `offers = ["attachments"]` is the one exception that any spot may use. See
[The app's own words](../../core/AGENTS.md#the-apps-own-words).
