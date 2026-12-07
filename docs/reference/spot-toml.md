# spot.toml

`spot.toml` names your spot's program, title, icon, uses, actions and events. This page lists every key it takes.
[Your first spot](../first-spot.md) writes one.

To check your file in your editor, point it at the JSON Schema that `openspot schema` prints. A key that Openspot
doesn't know is skipped; see [Versions](protocol.md#versions).

## The folder

A spot is a folder in `~/.config/openspot/spots`, such as `ports.spot`. Its id is the [`id`](#keys) key, or else the
folder's name without `.spot`.

The folder holds `spot.toml` and the program that `main` names. It may also hold `readme.md`, the Store's page about
the spot, and `samples/`; see [Show it in the Store](../build-and-check-a-spot.md#show-it-in-the-store).

| Limit       | Default                                                                      |
| ----------- | ---------------------------------------------------------------------------- |
| `spot.toml` | 64 KB.                                                                       |
| The folder  | 64 MB.                                                                       |
| A share     | 25 MB. It sends every file except hidden ones and `tests/`; see [Share your spot](../further/share.md). |

People choose where a spot shows; see [Choose where a spot shows](../use/the-panel.md#choose-where-a-spot-shows).

## Keys

These keys go at the top level, before the first table. Only `main` is required.

| Key        | Type   | Default            | Is                                                                     |
| ---------- | ------ | ------------------ | ---------------------------------------------------------------------- |
| `protocol` | number | `1`                | The protocol version. Openspot refuses a newer major version and asks people to update. |
| `main`     | text   | required           | The program that runs, such as `"ports.sh"`; see [The program](#the-program). |
| `build`    | text   | none               | The command line that makes `main`, such as `"make"`; see [The program](#the-program). |
| `title`    | text   | the folder's name  | The spot's name.                                                       |
| `icon`     | text   | none               | An SF Symbol, an emoji, an image file of the folder, or `#rrggbb`, drawn as a square. |
| `detail`   | text   | none               | The line under the title.                                              |
| `size`     | text   | `"wide"`           | The card's first size: `"small"`, `"wide"`, `"square"`, `"strip"` or `"large"`. People change it in Arrange. |
| `keywords` | [text] | none               | More words that find the spot in the panel's search.                   |
| `places`   | [text] | `["card"]`         | The [places](../../SPOTS.md#places) people can turn on; see [Places](#places). |
| `stay`     | bool   | `false`            | The program keeps running and gets each word on stdin. Not for a `.js` spot, and not with `files`. |
| `files`    | [text] | none               | The only folders it writes to outside its data folder, each starting with `/` or `~`; see [Write only to some folders](../remember/settings.md#write-only-to-some-folders). |
| `state`    | text   | none               | `"draft"` while you build it; see [Drafts](#drafts).                   |
| `views`    | [text] | none               | SwiftUI files that draw its own kinds of block. `["week.swift"]` makes `week`. |
| `id`       | text   | the folder's name  | Written on the first share and kept through a rename; see [The .spot file](spot-file.md). |

A name you give, such as of an action, a binding, an event or a view, has no dot and isn't a
[reserved word](#reserved-words). Your spot calls commands through its [`[uses]`](#uses).

### Places

- `"card"` gives the spot a card, which stays off the panel until people add it in Arrange. A spot with no `"card"`
  isn't in Arrange, and search finds it by name only when it has an action with a `title`.
- `"search"` adds the items of `show` to the search; see [Answer as people type](../react/typing.md). With `"search"`
  alone, search shows its items and not the spot.
- A spot has no card, whatever `places` says, when it hears no event, runs no `every`, and either answers only through
  `search = true` or shows each action with a `title` only in the `⌘K` menus of other spots.
- `"menubar"` starts off until people turn it on.
- People can take the spot out of each place in Settings, and show its sheet in the panel, a window or a float.

### Drafts

A spot with `state = "draft"` loads for `openspot check`, `openspot render` and `openspot spot run`. It shows nowhere,
runs nothing on its own, and `spot open` refuses it. Remove the key when the spot works.

## The program

A `.js` file runs inside the app; see [Write it in JavaScript](../further/javascript.md). Any other program runs as the
Mac runs it: a script with `#!`, or a binary. Openspot compiles no language. A compiled spot names the command that
makes its program in `build`, and `/bin/sh` runs it in the folder:

```toml
main = "ports"
build = "make"
```

`openspot spot build` and `openspot check spots` run `build` when a file of the folder is newer than the program. A load
never runs it, so build after each change:

```sh
openspot spot build ports
```

A share ships the built program, so a Mac with no developer tools runs it. It must be a universal binary, for Apple
silicon and Intel, or the share fails. A share also holds the source of the program and of each view;
`openspot check spots` fails without it. A fork runs the same `build`. Openspot builds each view itself.

## [uses]

A use lets your spot call some of Openspot's [commands](commands.md). Each key is one use, and its value says why, in
your words:

```text
[uses]
timer = "Reminds you at the time you pick."
```

People see your uses when they add your spot. `openspot check spots` fails on an unknown use, and the app refuses a spot
that lists one.

| Use          | Lets your spot                                                                   |
| ------------ | -------------------------------------------------------------------------------- |
| `app`        | Quit or update Openspot, or change its theme, its keys or the menu bar.          |
| `spots`      | Add, remove, change or run other spots, read their logs and their timelines, and read or change their settings.        |
| `screen`     | Take a screenshot or a recording.                                                |
| `windows`    | Read and move the windows of other apps.                                         |
| `color`      | Pick a colour on the screen.                                                     |
| `clipboard`  | Copy and read the clipboard.                                                     |
| `paste`      | Type the clipboard into the front app.                                           |
| `calendar`   | Read and add calendar entries.                                                   |
| `reminders`  | Read, add and tick reminders.                                                    |
| `power`      | Keep the Mac awake with its lid closed.                                          |
| `timer`      | Add, list and remove its timers.                                                 |
| `timeline`   | Keep and read its [timeline](../remember/timeline.md), and hear its events while the panel is closed. Only people can pause it or set how long it keeps. |
| `attachment` | Put an attachment in the panel's field; see [Attach what people work on](../connect/attachments.md). |
| `context`    | Read the front tab, the files selected in Finder and the selected text.          |
| `browser`    | Open a page, and close a browser's front tab.                                    |
| `network`    | Reach the network, such as with `env.fetch`, which reads 32 MB at most by default. |
| `full-access` | Run outside the sandbox: read and change files, reach the network and control other apps, such as with `osascript`. |

A program of the Mac, such as `open <url>`, needs no use. See [The commands of each use](#the-commands-of-each-use),
[What macOS gives Openspot](../../TRUST.md#what-macos-gives-openspot) for the permission each use needs, and
[The sandbox](../../TRUST.md#the-sandbox) for what `network` and `files` hold.

### The commands of each use

| Use         | The calls that need it |
| ----------- | ---------------------- |
| `app`       | `app quit`, `app restart`, each call of `theme` but `theme list`, `update check`, `update install`, `setting set` of `menubar`, `window`, `open`, `float`, `key.<action>` or of the spot `openspot`, and `panel open`, `close`, `reset`, `type`, `key` and `press` |
| `spots`     | `spot add`, `spot remove`, `spot allow`, `spot edit`, `spot prompt`, `spot share`, `spot delete`, `spot new`, `spot build`, `spot run`, `spot log`, `spot publish`, `access grant`, `store list`, `store get`, `store update`, `store revert`, `store add`, `store remove`, `store folders`, `setting list`, and `setting get`, `set` or `change` of another spot |
| `screen`    | `screen sources`, `screen shot` and `screen record`                                                                                                             |
| `windows`   | `window frame` and `window move`                                                                                                                                |
| `color`     | `color pick`                                                                                                                                                    |
| `clipboard` | `clipboard copy` and `clipboard read`                                                                                                                           |
| `paste`     | `clipboard paste`                                                                                                                                               |
| `calendar`  | each call of `calendar`                                                                                                                                         |
| `reminders` | each call of `reminders`                                                                                                                                        |
| `power`     | `power lid-closed`                                                                                                                                              |
| `timeline`  | each call of `timeline` but `keep`, `pause` and `resume`, which only people can make; `timeline list` of another spot's timeline, or of every timeline, needs `spots` instead. A spot with it runs on the events of its `[on]` also while the panel is closed. |
| `timer`     | each call of `timer`                                                                                                                                            |
| `attachment` | `attachment add`. A spot with it runs when the panel opens and puts a value in the panel's field. It stays off the panel unless it has a sheet.                                             |
| `context`   | `front app`, `browser tab`, `browser tabs`, `selection read`, `access list` and `access ask`. A read from `show` never asks macOS for permission, and fails when Openspot doesn't have it yet.                                             |
| `browser`   | `browser open` and `browser close`. Each asks macOS for the Automation permission for the browser, as a read of its tabs does.                                             |
| `network`   | No call. The spot reaches the network. A fetch reads up to 32 MB.                                    |
| `full-access` | No call. The spot runs outside the sandbox, with each permission people gave Openspot. The Store warns before people install it. |
| `account`   | `account new`, `account sign-out`, `account sync` and `app forget`. Only a spot of `core/openspot.spot` can have it; see [The account](../../TRUST.md#the-account). |

- A call whose use the manifest doesn't name fails. Openspot tells people once a day for each spot and use, and the spot
  shows Needs permission in Settings until they allow it; see
  [Let a spot use what it was refused](../../TRUST.md#let-a-spot-use-what-it-was-refused). `openspot check spots` can't
  report such a call, because only a run shows it. `openspot spot stats` lists each one.
- Each `action=` of a button of a [peek](../show/peek.md) is one `openspot` command. It runs in Openspot under the uses
  of the spot whose sheet shows it, and starts no shell. A peek that the Timeline keeps still shows its spot's words
  after that spot is gone, but drops each button that would run the spot.
- Only your own processes can reach the API.
- Only its own spot reads a secret setting, with `setting get`, and only its row in Settings changes it. For another
  spot or Terminal, `setting get` prints `•••`, `setting list` prints `set`, and `setting set` fails. Openspot keeps a
  secret in the Keychain, under the spot's id and the setting's key, never in the config, and removes it with the spot.

### How Openspot knows the caller

Openspot knows which spot makes each `openspot` call by [the link](protocol.md#the-link) on file descriptor 11, not by
the process's variables. Each process the spot starts inherits it, so leave fd 11 open. From Swift, use `posix_spawn`,
since Foundation's `Process` closes it. An app the spot opens doesn't get the link, which ends with the spot's process.
A process that closed fd 11 is still known by the process group Openspot started it in, but can't use `openspot run` or
`openspot emit`. A call that runs in its own process, such as one the running app hands back, has only the rights of the
spot's process.

### Descriptions

The value of a use is its description. Openspot shows it, in place of a line about macOS, when it asks people for the
macOS permission the use needs.

## Types

Each setting, input, output, value of an event and [field](blocks.md#fields) takes one of these types:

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

Each setting is one choice people make in your spot's Settings. Declare it as `name = "<type>"`, such as
`city = "text"`, or as a table with these keys:

| Key           | Type   | Default              | Is                                                |
| ------------- | ------ | -------------------- | ------------------------------------------------- |
| `type`        | text   | required             | One of the [types](#types), except `attachment`.  |
| `title`       | text   | the name, capitalised | The words of its row.                            |
| `description` | text   | none                 | What it's for.                                    |
| `icon`        | text   | none                 | The icon of its row.                              |
| `default`     | value  | none                 | The value until people choose one. Not for a list. |
| `options`     | [text] | none                 | The values of a `choice`, which needs at least one. |

A setting takes no [reserved name](#reserved-words), and its name holds no space.

## [actions.\<id\>]

Each action is one table, named by its id. Openspot runs `<program> <id>` with its inputs. The caller waits for the
outputs, a failure, or exit code 4 when people close what it shows. An action with no keys is one line:

```toml
[actions.trash]
```

Each word a press runs is declared here: the `action=` of a button, a field or an item, the id of a button or a field with
no `action=`, and each `spot.send` of a view. `openspot check spots` fails on an undeclared one. `press` needs no table.

| Key              | Type   | Default      | Is                                                          |
| ---------------- | ------ | ------------ | ----------------------------------------------------------- |
| `title`          | text   | none         | The words people run it by. With none, only a button, a view, a timer or another spot runs it. |
| `detail`         | text   | none         | A line under the title, in the `⌘K` menu, the search and `openspot spot actions`. |
| `icon`           | text   | the spot's   | Its icon.                                                   |
| `dry-run`        | bool   | `false`      | `true` runs it first as a read; see [Dry-run](#dry-run).    |
| `confirm`        | text   | none         | What the toast says while the action waits; see [Confirm](#confirm). |
| `close`          | bool   | `true`       | `false` keeps the panel open after it runs.                 |
| `takes`          | [text] | none         | The kinds of file a `[file]` input takes, such as `["png"]`, `["folder"]` or `["*"]`; see [How it takes it](../connect/attachments.md#how-it-takes-it). |
| `offers`         | [text] | none         | `["attachments"]` shows it only for an attachment; see [Offer an action](../connect/attachments.md#offer-an-action). |
| `uses`           | table  | none         | The [uses](#uses) only this action needs, such as `{ paste = "Types the date." }`. |
| `inputs.<name>`  | type or table | none  | A value it takes, as a type or an [input](#an-input) table. |
| `outputs.<name>` | type or table | none  | A value it gives back, as a key of its [`out=` answer](protocol.md#the-answer). |

- The one action of a spot with a sheet runs on Return only when it closes the panel.
- The spot opens without the permissions of an action's own `uses`, and only that action waits for it.

### Confirm

A press of an action or a button with `confirm` shows a toast of the words, such as `Deleting the link.`, and a ring
that empties over the Time to undo people set, 10 seconds by default. Then the action runs. A click on the toast, or the
fix key `⌥⌘O`, undoes the press. Write the words as what will happen. A run by `openspot spot run` or by another spot
doesn't wait, and a quit during the wait drops the run.

### Dry-run

An action with `dry-run = true` first runs as a read, with `input.openspot.dry-run=true`, and prints what it would do.
People see it, and Return runs the action for real. An agent asks with `--dry-run`:

```sh
openspot spot run cleanup purge --dry-run
```

Give it only to an act that can't be undone, such as `rm`. An act that can be undone, such as a move to the Trash, just
happens and names what it moved.

## An input

An input, an output or a value of an event takes a type alone, such as `url = "url"`, or a table with these keys:

| Key           | Type   | Default  | Is                                                              |
| ------------- | ------ | -------- | --------------------------------------------------------------- |
| `type`        | text   | required | One of the [types](#types).                                     |
| `required`    | bool   | `false`  | `true`: it can't be empty.                                      |
| `default`     | value  | none     | Its value when it's given none. Not for a list.                 |
| `description` | text   | none     | What it is. A form shows it as the placeholder.                 |
| `options`     | [text] | none     | The values of a `choice`, which needs at least one.             |
| `pattern`     | text   | none     | A regular expression each value matches. Only for a `url` or a `text`. |

## [bindings]

`name = { spot = "<id>" }` names one spot that your spot calls or hears, such as `picker = { spot = "reminders" }`. Your
spot runs `<binding>.<action>` and hears `<binding>.<event>` only of a spot it binds. A spot bound as `history`
opens on `⌘Y` in place of the Timeline, such as `history = { spot = "clipboard-history" }`. A name holds no space and no dot,
and is no [reserved word](#reserved-words), or `openspot check spots` fails. See
[Talk to other spots](../connect/other-spots.md).

## [events.\<name\>]

One table for each event your spot sends with `openspot emit`. Each key is one value of the event, with its type or an
[input](#an-input) table. A name holds no space and no dot.

## [on]

`[on]` says when Openspot runs your spot on its own. Each key is off by default. It runs the word of the same name in
[Words Openspot calls](#words-openspot-calls), or `show` where that table says so.

- `"openspot.<event>" = true` hears an event of Openspot. A regex in place of `true`, such as
  `"openspot.power.change" = "^battery$"`, runs only when the event's value matches.
- `"<binding>.<event>" = true` hears an event of a spot you bind.
- `every = 60` runs again and again while the spot shows, each so many seconds.
- `schedule = ["0 9 * * 1-5"]` runs at each cron line, shown or not.
- `command = ["hex"]` runs when people type `/hex` in the panel's search.
- `search = true` runs as people type in the panel's search, with `input.openspot.query`. Your spot prints items, or
  exits with nothing; see [Answer as people type](../react/typing.md).
- `"openspot.attachment.pick"` takes a regex of the front app's bundle ID, or `"browsers"`; see
  [Give a value](../connect/attachments.md#give-a-value).
- `"openspot.cache.<name>"` takes an age, such as `"1d"`; see [Keep a copy that goes old](../remember/cache.md).
- `"openspot.calendar.change"` and `"openspot.reminders.change"` take `{ days = 30 }`, the days ahead your spot reads,
  as `--days` of `openspot calendar events`, where day 1 is today. `true` reaches 14 days. Openspot watches the most
  days that any spot names.

## Words Openspot calls

Openspot runs your program with a word, such as `ports.sh press`, in one of two modes. A read prints a frame and changes
nothing, and [a command that changes the Mac](../../app/Help/commands.md#the-commands-that-fail-in-a-read) fails in it.
An act may change the Mac, and the Timeline keeps it. An event that runs `show` is a read, and one with its own handler
is an act. [What each word gets](protocol.md#what-each-word-gets) lists each word's inputs.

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

An event of the Mac reaches your spot only while it shows. `openspot.app.launch`, `openspot.app.update`,
`openspot.spot.install`, an event of a spot you bind, and every event for a spot with the use `timeline` always come.

A reaction may call the actions of a spot it binds, run the commands its uses allow, and write its own data. It opens a
sheet or a form only when an act of a person started its chain, such as an install or a press in another spot. A
reaction to the Mac, a timer or a schedule runs the [`notify` command](commands.md#a-notification) instead; see
[What a reaction may do](../react/mac-events.md#what-a-reaction-may-do).

### After an install

`openspot.spot.install` comes once when people install your spot from the Store, a `.spot` file or an `openspot://`
link, after Openspot puts it on top of the panel and selects its card. `openspot spot add`, New spot and the spots of a
first launch don't send it. A sheet or a window opens only when the handler runs `openspot spot open`, with any id. A
sheet or a form already open in the panel stays, and then the panel doesn't open on your spot. See
[Set up after an install](../remember/settings.md#set-up-after-an-install).

## Reserved words

Your spot's actions, bindings, events and settings take none of these words, or `openspot check spots` fails.

| Kind          | Words                                                                                  |
| ------------- | -------------------------------------------------------------------------------------- |
| Handler words | `show`, `press`, `search`, `every`, `schedule`, `drag`, `command`: the only words of Openspot without a dot. |
| Prefix        | `openspot`: each other word Openspot calls starts with `openspot.`, and a later version adds words only there. |
| Keys          | `openspot`, which holds each input Openspot adds, and `data`, which holds your keys on an item. |
| Setting names | `icon`, `menubar`, `attachment`, `menu`, `open`, `float`, `search`, `panel`, `tray`, `window`, `files`, any `key.<action>`, and each of Openspot's own settings, such as `slow`. |

## The app's own keys

`edits`, `starts`, `[scripts.<name>]`, and `offers`, `shortcut` and `when` in an action, work only in Openspot's own
spots, except `offers = ["attachments"]`; see [The app's own words](../../core/AGENTS.md#the-apps-own-words).
