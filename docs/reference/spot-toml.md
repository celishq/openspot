# spot.toml

`spot.toml` names your spot and says what it adds: its actions, its events and whom it may reach. `openspot schema`
prints its JSON Schema, for your editor. [Versions](protocol.md#versions) says what Openspot does with an unknown key.

## The folder

A spot is a folder in `~/.config/openspot/spots`, such as `ports.spot`. Its id is the [`id`](#keys) key, or else the
folder's name without `.spot`. It holds `spot.toml` and the program that `main` names. It may hold `readme.md`, the
Store's page about it, and `samples/`; see [Show it in the Store](../build-and-check-a-spot.md#show-it-in-the-store).

By default the folder holds 64 MB at most, and a share 25 MB. A share sends every file but the hidden ones and `tests/`;
see [Share your spot](../further/share.md). People choose where a spot shows; see
[Choose where a spot shows](../use/the-panel.md#choose-where-a-spot-shows).

## Keys

The keys of the top level, before the first table. A key left out takes its default, which follows its type.

| Key        | Is                                                                                    |
| ---------- | ------------------------------------------------------------------------------------- |
| `protocol` | number, `1`: the protocol version. Openspot refuses a newer major version and asks people to update. |
| `main`     | text, required: the program that runs, such as `"ports.sh"`; see [The program](#the-program). |
| `build`    | text: the command line that makes `main`, such as `"make"`; see [The program](#the-program). |
| `title`    | text, the folder's name: the spot's name.                                             |
| `icon`     | text: an SF Symbol, an emoji, an image file of the folder, or `#rrggbb`, drawn as a square. |
| `detail`   | text: the line under the title.                                                       |
| `size`     | text, `"small"`: the card's first size, `"wide"`, `"square"`, `"strip"` or `"large"`. People change it in Arrange. |
| `keywords` | [text]: more words that find the spot in the panel's search.                          |
| `places`   | [text], `["card"]`: the [places](../../SPOTS.md#places) people can turn on; see [Places](#places). |
| `stay`     | bool, `false`: the program keeps running and gets each word on stdin. Not for a `.js` spot. |
| `files`    | [text]: the only folders it writes to outside its data folder; see [Write only to some folders](../remember/settings.md#write-only-to-some-folders). |
| `state`    | text: `"draft"` while you build it; see [Drafts](#drafts).                            |
| `views`    | [text]: SwiftUI files that draw its own kinds of block. `["week.swift"]` makes `week`. |
| `id`       | text, the folder's name: written on the first share, kept through a rename; see [The .spot file](spot-file.md). |

The commands a spot may call are its [`[uses]`](#uses). A name your spot gives, such as of an action, a binding, an
event or a view, holds no dot and is no [reserved word](#reserved-words).

### Places

- `"card"` gives the spot a card, which starts off the panel until people add it in Arrange. A spot with no `"card"` is not in Arrange, and search finds it by name only when it has
  an action with a `title`.
- `"search"` adds the rows of `show` to the search; see [Answer as people type](../react/typing.md). With `"search"`
  alone, search shows its rows and not the spot.
- A spot that hears no event and runs no `every`, whose answer is only `search = true` or whose every action with a `title` shows
  only in the `⌘K` menus of other spots, has no card, whatever `places` says.
- `"menubar"` starts off until people turn it on.
- People can take the spot out of each place in Settings, and show its sheet in the panel, a window or a float.

### Drafts

A spot with `state = "draft"` loads for `openspot check`, `openspot render` and `openspot spot run`. It shows nowhere,
runs nothing by itself, and `spot open` refuses it. Remove the key when the spot works.

## The program

A `.js` file runs inside the app; see [Write it in JavaScript](../further/javascript.md). Any other program runs as the
Mac runs it: a script with `#!`, or a binary. Openspot builds no language. A compiled spot names the command that makes
its program in `build`, which `/bin/sh` runs in the folder:

```toml
main = "ports"
build = "make"
```

`openspot spot build` and `openspot check spots` run `build` when a file of the folder is newer than the program. A load
never runs it, so build after each change:

```sh
openspot spot build ports
```

A share ships the built program, so a Mac with no developer tools runs it. It must be a universal binary, for Apple and
Intel, or the share fails. A share also holds the source of the program and of each view, and `openspot check spots`
fails when it is missing. A fork runs the same `build`. Openspot builds each view itself.

## [uses]

Openspot's commands are its own actions, and a use lets your spot call some of them. Each key is one use, and its value
says why, in your words:

```text
[uses]
timer = "Reminds you at the time you pick."
```

People see your uses when they add your spot. A command whose use is missing fails, and Openspot tells people once a
day. `openspot check spots` fails on an unknown use, and the app refuses a spot that lists one.

| Use          | Lets your spot                                                                   |
| ------------ | -------------------------------------------------------------------------------- |
| `app`        | Quit or update Openspot, or change its theme, its keys or the menu bar.          |
| `spots`      | Add, remove, change or run other spots, read their logs, and read or change their settings.        |
| `screen`     | Take a screenshot or a recording.                                                |
| `windows`    | Read and move the windows of other apps.                                         |
| `color`      | Pick a colour on the screen.                                                     |
| `clipboard`  | Copy and read the clipboard.                                                     |
| `paste`      | Type the clipboard into the front app.                                           |
| `calendar`   | Read and add calendar entries.                                                   |
| `reminders`  | Read, add and tick reminders.                                                    |
| `power`      | Keep the Mac awake with its lid closed.                                          |
| `timer`      | Add, list and remove its timers.                                                 |
| `timeline`   | Keep and read its [timeline](../remember/timeline.md), and hear its events while the panel is closed. Only the person pauses it or sets how long it keeps. |
| `attachment` | Put a chip in the panel's field; see [Attach what people work on](../connect/attachments.md). |
| `context`    | Read the front tab, the files selected in Finder and the selected text.          |
| `browser`    | Open a page, and close a browser's front tab.                                    |
| `network`    | Reach the network, such as with `env.fetch`, which reads 32 MB at most by default. |

A program of the Mac, such as `open <url>`, needs no use. [The commands of each use](#the-commands-of-each-use) lists them,
[What macOS gives Openspot](../../TRUST.md#what-macos-gives-openspot) the macOS access each needs, and
[The sandbox](../../TRUST.md#the-sandbox) what `network` and `files` hold.

### The commands of each use

| Use         | The calls that need it |
| ----------- | ---------------------- |
| `app`       | `app quit`, `app restart`, each call of `theme` but `theme list`, `update check`, `update install`, `setting set` of `menubar`, `window`, `open`, `float`, `key.<action>` or of the spot `openspot`, and each call of `panel` but `panel state` and `panel wait` |
| `spots`     | `spot add`, `spot remove`, `spot allow`, `spot edit`, `spot prompt`, `spot share`, `spot delete`, `spot new`, `spot run`, `spot log`, `access grant`, `store list`, `store get`, `store update`, `store revert`, `store add`, `store remove`, `store folders`, `setting list`, and `setting get`, `set` or `change` of another spot |
| `screen`    | `screen sources`, `screen shot` and `screen record`                                                                                                             |
| `windows`   | `window frame` and `window move`                                                                                                                                |
| `color`     | `color pick`                                                                                                                                                    |
| `clipboard` | `clipboard copy` and `clipboard read`                                                                                                                           |
| `paste`     | `clipboard paste`                                                                                                                                               |
| `calendar`  | each call of `calendar`                                                                                                                                         |
| `reminders` | each call of `reminders`                                                                                                                                        |
| `power`     | `power lid-closed`                                                                                                                                              |
| `timeline`  | each call of `timeline` but `keep`, `pause` and `resume`, which only you can make; `timeline list` of another spot's timeline needs `context` instead. A spot with it runs on the events of its `[on]` also while the panel is closed. |
| `timer`     | each call of `timer`                                                                                                                                            |
| `attachment` | `attachment add`. A spot with it runs when the panel opens and puts a value in the panel's field. It stays off the panel unless it has a sheet.                                             |
| `context`   | `front app`, `browser tab`, `browser tabs`, `selection read`, `access list` and `access ask`. A read from `show` never asks macOS for access, and fails when Openspot doesn't have it yet.                                             |
| `browser`   | `browser open` and `browser close`. Each asks macOS for the Automation access to the browser, as a read of its tabs does.                                             |
| `network`   | No call. The spot reaches the network. A fetch reads up to 32 MB.                                    |
| `account`   | `account new`, `account sign-out`, `account sync` and `app forget`. Only a spot of `core/openspot.spot` can have it; see [The account](../../TRUST.md#the-account). |
| `agent`     | No call. The spot and the agent it starts run outside the sandbox, so the agent reaches its own account, the network and your files, and can open a terminal. Only a spot of `core/openspot.spot` can have it: New spot. |

- A call that needs a use the manifest doesn't name fails. Openspot tells you once a day for each spot and use, and the
  spot shows as Needs permission in Settings until you allow the use; see [Let a spot use what it was refused](../../TRUST.md#let-a-spot-use-what-it-was-refused).
  `openspot check spots` can't report such a call, because only a run shows it. `openspot spot stats` lists each one.
- Each `action=` of a button of a [peek](../show/peek.md) is one `openspot` command, which runs in Openspot under the
  uses of the spot whose sheet shows it, and starts no shell. A peek that the Timeline keeps shows the words its spot
  wrote after that spot is gone, and keeps no button that would run the spot.
- Only your own processes can reach the API.
- No other spot and no Terminal reads a secret setting. `setting get` prints `•••` for it, and `setting list` prints
  `set`. `setting set` of it fails. Only its own spot reads it, with `setting get`, and only its row in Settings changes it.
  Openspot keeps a secret in the Keychain, under the spot's id and the setting's key, never in the config, and removes
  it with the spot.

### How Openspot knows the caller

Openspot knows which spot makes each call of `openspot` by the link it gives each process of the spot on file descriptor
11, not from the variables of the process. Each process that the spot starts inherits it, so leave fd 11 open, and start
a command from Swift with `posix_spawn`, since Foundation's `Process` closes it. An app that the spot opens doesn't get
it, and the link ends with the spot's process. A process of the spot that closed fd 11 is still known by the process
group that Openspot started it in, but only the link lets it run another spot with `openspot run` or tell other spots
with `openspot emit`. A call that runs in a process of its own, such as one that the running app hands back, runs with
the rights of the spot's process and nothing more.

### Descriptions

The value of a use is its description. Openspot shows it, in place of a line about macOS, when it asks people for the
macOS access the use needs.

## Types

Each setting, input, output, value of an event and [field](blocks.md#fields) takes one of these types.

| Type         | A value is                                                          |
| ------------ | ------------------------------------------------------------------- |
| `text`       | Any text.                                                           |
| `number`     | A number, such as `4` or `2.5`.                                     |
| `url`        | An address with a scheme, such as `https://example.com`.            |
| `date`       | An ISO 8601 day or time, such as `2026-11-22T09:00:00Z`.            |
| `duration`   | A number of seconds, 0 or more.                                     |
| `bool`       | `true` or `false`.                                                  |
| `choice`     | One of its `options`. `[choice]` takes several.                     |
| `file`       | A path that starts with `/`.                                        |
| `secret`     | Words kept in the Keychain. Its form asks for 8 characters or more. |
| `shortcut`   | A key with modifiers that people record, such as `cmd+shift+k`.     |
| `attachment` | A link, words or files, for an input; see [Take any kind](../connect/attachments.md#take-any-kind). |
| `[<type>]`   | A list, such as `[file]`: one line for each value, with the key repeated. |

## [settings]

`name = "<type>"`, or `name = { ... }` with these keys, declares one choice people make in your spot's Settings. A
setting takes no [reserved name](#reserved-words).

| Key           | Is                                          |
| ------------- | ------------------------------------------- |
| `type`        | Its type. Required.                         |
| `title`       | The words of its row, the name capitalised by default. |
| `description` | What it's for.                              |
| `icon`        | The icon of its row.                        |
| `default`     | The value until people choose one.          |
| `options`     | The values of a `choice`.                   |

## [actions.\<id\>]

One table for each call your spot answers. Openspot runs `<program> <id>` with its inputs. The caller waits for the
outputs, a failure, or exit code 4 when people close what it shows. An action with no keys is one line:

```toml
[actions.trash]
```

Each word a press runs is declared here: the `action=` of a button, a field or a row, the id of a button or a field with
no `action=`, and each `spot.send` of a view. `openspot check spots` fails on an undeclared one. `press` needs no table.

| Key              | Is                                                                          |
| ---------------- | --------------------------------------------------------------------------- |
| `title`          | The words people run it by. With none, only a button, a view, a timer or another spot runs it. |
| `detail`         | A line under the title, in the ⌘K menu, the search and `openspot spot actions`. |
| `icon`           | Its icon, the spot's by default.                                            |
| `dry-run`        | `true` runs it first as a read; see [Dry-run](#dry-run).                    |
| `confirm`        | What the toast says while the action waits; see [Confirm](#confirm).        |
| `close`          | `false` keeps the panel open after it runs.                                 |
| `takes`          | The kinds of file a `[file]` input takes, such as `["png"]`, `["folder"]` or `["*"]`; see [How it takes it](../connect/attachments.md#how-it-takes-it). |
| `offers`         | `["attachments"]` shows it only for a chip; see [Offer an action](../connect/attachments.md#offer-an-action). |
| `uses`           | The [uses](#uses) only this action needs, such as `{ paste = "Types the date." }`. |
| `inputs.<name>`  | A value it takes, a type or an [input](#an-input) table.                    |
| `outputs.<name>` | A value it gives back, as a key of its [`out=` answer](protocol.md#the-answer). |

- The one action of a spot with a sheet runs on Return only when it closes the panel.
- The spot opens without the access of an action's own `uses`, and only that action waits for it.

### Confirm

A press of an action with `confirm`, or of a button with it, runs nothing at once. A toast shows the words, such as
`Deleting the link.`, and a ring that empties over the person's Time to undo, 10 seconds unless they change it. Then
the action runs. A click on the toast or the fix key, `⌥⌘O`, undoes the press, and the action never runs. Write the
words as what will happen. A run by `openspot spot run` or by another spot does not wait, and a quit during the wait
drops the run.

### Dry-run

An action with `dry-run = true` runs first with `input.openspot.dry-run=true`. That run is a read: it changes nothing
and prints what the action would do. People see it, and Return runs the action for real. An agent asks with
`--dry-run`:

```sh
openspot spot run cleanup purge --dry-run
```

Give it only to an act that can't be undone, such as `rm`. An act that can be undone, such as a move to the Trash,
just happens and names what it moved.

## An input

An input, an output or a value of an event takes a type alone, such as `url = "url"`, or a table with these keys.

| Key           | Is                                                              |
| ------------- | --------------------------------------------------------------- |
| `type`        | Its type. Required.                                             |
| `required`    | `true`: it can't be empty.                                      |
| `default`     | Its value when it's given none. Not for a list.                 |
| `description` | What it is. A form shows it as the placeholder.                 |
| `options`     | The values of a `choice`.                                       |
| `pattern`     | A regular expression each value of a `url` or a `text` matches. |

## [bindings]

`name = { spot = "<id>" }` names one spot that your spot calls or hears, such as `picker = { spot = "snooze" }`. Your
spot runs `<binding>.<action>` and hears `<binding>.<event>` only of a spot it binds. A name holds no space and no dot,
and is no [reserved word](#reserved-words), or `openspot check spots` fails. See
[Talk to other spots](../connect/other-spots.md).

## [events.\<name\>]

One table for each event your spot sends with `openspot emit`. Each key is one value of the event, with its type or an
[input](#an-input) table. A name holds no space and no dot.

## [on]

When Openspot runs your spot by itself. Each key is off by default. It runs the word of the same name in
[Words Openspot calls](#words-openspot-calls), or `show` where that table says so.

- `"openspot.<event>" = true` hears an event of Openspot. A regex in place of `true`, such as
  `"openspot.power.change" = "^battery$"`, runs only when the event's value matches.
- `"<binding>.<event>" = true` hears an event of a spot you bind.
- `every = 60` runs again and again while the spot shows, each so many seconds.
- `schedule = ["0 9 * * 1-5"]` runs at each cron line, shown or not.
- `command = ["hex"]` runs when people type `/hex` in the panel's search.
- `search = true` runs as people type in the panel's search, with `input.openspot.query`. Your spot prints rows, or
  exits with nothing; see [Answer as people type](../react/typing.md).
- `"openspot.attachment.pick"` takes a regex of the front app's bundle ID, or `"browsers"`; see
  [Give a value](../connect/attachments.md#give-a-value).
- `"openspot.cache.<name>"` takes an age, such as `"1d"`; see [Keep a copy that goes old](../remember/cache.md).
- `"openspot.calendar.change"` and `"openspot.reminders.change"` take `{ days = 30 }`, the days ahead your spot reads,
  as `--days` of `openspot calendar events`, where day 1 is today. `true` reaches 14 days. Openspot watches the most
  days that any spot names.

## Words Openspot calls

Openspot runs your program with a word, such as `ports.sh press`, in one of two modes. A read prints a frame and
changes nothing, and a command that changes the Mac fails in it; see
[the commands that fail in a read](../../app/Help/commands.md#the-commands-that-fail-in-a-read). An act may change the
Mac, and the Timeline keeps it. An event that runs `show` is a read, and one with its own handler an act.
[What each word gets](protocol.md#what-each-word-gets) lists the inputs of each.

| Word | Mode, and when it comes |
| ---- | ----------------------- |
| `show` | read: when Openspot needs what the spot shows, and on each event that runs it. |
| `openspot.panel.open` | read: runs `show` at each open of the panel, and once at start. |
| `openspot.sheet.open` | read: runs `show` at each open of your sheet. |
| `openspot.spot.want` | read: runs `show` when a card or the search first shows your spot in an open. |
| `search` | read: as people type in the panel's search. |
| `every` | read: each `every` seconds while your spot shows. |
| `openspot.sheet.text` | read: at each change of your sheet's search text. |
| `openspot.sheet.more` | read: when people scroll near the end of your sheet's list. |
| `openspot.cache.<name>` | read: when a read finds the cache missing or old. |
| `openspot.attachment.pick` | read: when Tab first picks your source's chip in an open. |
| `<action>`, dry-run | read: before an action with `dry-run = true` runs for real. |
| `press` | act: at a press of a selected block with no `action=`. |
| `drag` | act: when people drag out rows that have a `file`. |
| `command` | act: at `/<word>` in the panel's search. |
| `schedule` | act: at each cron line. |
| `<action>` | act: when people, a button, a field, a row, a view, a timer or another spot run it. |
| `openspot.setting.change` | act: at `openspot setting change <name>`, for a setting not `secret` and with no `options`. |
| `openspot.clipboard.change` | act: the clipboard changes. |
| `openspot.app.front` | act: another app comes to the front. |
| `openspot.app.update` | act: openspot has downloaded an update. |
| `openspot.app.launch` | act: once when Openspot starts. |
| `openspot.access.change` | act: a macOS access turns on or off, once Openspot has read it before. |
| `openspot.spot.install` | act: once after an install; see [After an install](#after-an-install). |
| `openspot.screen.wake` | act: the screen wakes. |
| `openspot.system.load` | act: every 5 seconds by default. |
| `openspot.power.change` | act: the power source or the battery's percent changes. |
| `openspot.disk.mount` | act: a disk mounts. |
| `openspot.device.connect` | act: a USB device connects. |
| `openspot.calendar.change` | act: a calendar entry from yesterday through your days changes. |
| `openspot.reminders.change` | act: a reminder due through your days, or done since yesterday, changes. |
| `<binding>.<event>` | act: a spot you bind sends the event. |

An event of the Mac reaches your spot only while it shows. `openspot.app.launch`, `openspot.app.update`,
`openspot.spot.install`, an event of a spot you bind, and every event for a spot with the use `timeline` always come.

A reaction may call the actions of a spot it binds, run the commands its uses allow and write its own data. It opens a
sheet or a form only when a person's act started its chain, such as an install or a press in another spot. A reaction
to the Mac, a timer or a schedule runs the [`notify` command](commands.md#a-notification) instead; see
[What a reaction may do](../react/mac-events.md#what-a-reaction-may-do).

### After an install

`openspot.spot.install` comes once when people install your spot from the Store, a `.spot` file or an `openspot://`
link, after Openspot puts it on top of the panel and selects its card. `openspot spot add`, New spot and the spots of a
first launch send none. Openspot opens a sheet or a window only when the handler runs `openspot spot open`, with any
id. A sheet or a form already open in the panel stays, and the panel then does not open on your spot. See
[Set up after an install](../remember/settings.md#set-up-after-an-install).

## Reserved words

Your spot's actions, bindings, events and settings take none of these words, or `openspot check spots` fails.

| Kind          | Words                                                                                  |
| ------------- | -------------------------------------------------------------------------------------- |
| Handler words | `show`, `press`, `search`, `every`, `schedule`, `drag`, `command`: the only words of Openspot without a dot. |
| Prefix        | `openspot`: each other word Openspot calls starts with `openspot.`, and a later version adds words only there. |
| Keys          | `openspot`, which holds each input Openspot adds, and `data`, which holds your keys on a row. |
| Setting names | `icon`, `menubar`, `attachment`, `menu`, `open`, `float`, `search`, `panel`, `tray`, `window`, `files`, any `key.<action>`, and each of Openspot's own settings, such as `slow`. |

## The app's own keys

`edits`, `starts`, `[scripts.<name>]`, and `offers`, `shortcut` and `when` in an action, work only in Openspot's own
spots, except `offers = ["attachments"]`; see [The app's own words](../../core/AGENTS.md#the-apps-own-words).
