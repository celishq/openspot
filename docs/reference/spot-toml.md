# spot.toml

`spot.toml` names your spot and says what it adds: its actions, its events and whom it may reach. `openspot schema`
prints the JSON Schema of the file, for your editor.

```toml
main = "ports.sh"
title = "Ports"
icon = "network"

[on]
every = 10
```

`openspot check spots` fails on a key it doesn't know. When the app loads a spot, it skips such a key and logs it once,
so a spot written for a later version of protocol 1 still runs.

## The folder

A spot is a folder in `~/.config/openspot/spots`, such as `ports.spot`. Its id is the folder's name without `.spot`,
and it holds 64 MB at most. A spot you share holds 25 MB at most; see
[Share your spot](../further/share.md).

| File             | Is                                                                                  |
| ---------------- | ----------------------------------------------------------------------------------- |
| `spot.toml`      | This file. Required.                                                                |
| `<name>.<ext>`   | The program that [`main`](#keys) names, such as `ports.sh`, `ports.js` or a binary. Required. |
| `readme.md`      | The page the Store shows about your spot.                                           |
| `samples/`       | Frames of what your spot shows, with made-up data, for the Store; see [Show it in the Store](../build-and-check-a-spot.md#show-it-in-the-store). |

People choose where your spot shows, as [Choose where a spot shows](../../MANUAL.md#choose-where-a-spot-shows) says.

## Keys

Each key of the top level, before the first table.

| Key        | Type   | Is                                                                                         |
| ---------- | ------ | ------------------------------------------------------------------------------------------ |
| `protocol` | number | The version of the protocol the spot is written for: `1`, which is also the value when the key is missing. Openspot refuses a spot of a newer major version and asks people to update Openspot. |
| `main`     | text   | The program that runs, such as `"ports.sh"`; see [The program](#the-program). Required. A spot without it runs the program named like its folder, and `openspot check` says so. |
| `build`    | text   | The command line that makes the program `main` names, such as `"cargo build --release"`; see [The program](#the-program). |
| `title`    | text   | The name of the spot. The folder's name by default.                                        |
| `icon`     | text   | An SF Symbol, an emoji, an image file of the folder, or a colour as `#rrggbb`, which shows as a square of it. |
| `detail`   | text   | The line under the title.                                                                  |
| `size`     | text   | The size its card starts at: `"small"`, `"wide"`, `"square"`, `"strip"` or `"large"`. With no `size`, it is `"wide"`. People can change it in Arrange. |
| `keywords` | [text] | More words that find the spot in the panel's search.                                       |
| `query`    | text   | The text the field of its sheet holds when the sheet opens, such as `spot:clipboard `. An opener's own text, such as `--query` of `openspot spot open`, comes first. |
| `uses`     | [text] | The commands of Openspot it may call; see [Uses](#uses).                                   |
| `places`   | [text] | The [places](../../PROTOCOL.md#places) people can turn on: `"card"`, a card on the panel, which starts there, `"search"`, its rows in the panel's search, `"menubar"`, the menu bar, and `"window"`, a window or a float of its sheet, which needs a sheet. The menu bar and the window start off until people turn them on. With no `places`, it is `["card"]`. A spot with no `"card"` is not in Arrange, and search finds it by its name only when it has an action with a `title`. With `"search"` alone, search shows its rows and not itself. People can still take it out of each place in Settings. |
| `stay`     | bool   | Whether the script keeps running and gets each word on stdin. Not for a `.js` spot.         |
| `writes`   | [text] | The only folders it writes to, such as `["~/.npm/_cacache"]`; see [Write only to some folders](../remember/settings.md#write-only-to-some-folders). |
| `state`    | text   | `"draft"` while the spot is built: it loads for `openspot check`, `openspot render` and `openspot spot run`, but shows nowhere, runs nothing by itself, and `spot open` refuses it. Remove it when the spot works. |
| `views`    | [text] | The SwiftUI files that draw its own kinds of block. `["week.swift"]` makes the kind `week`. Openspot builds each, since it draws inside the app. |
| `id`       | text   | The lasting id of the spot, which Openspot writes on its first share. Keep it when you rename the folder; see [The .spot file](spot-file.md). |
| `share`    | [text] | The files and folders that a share sends, such as `["ports.sh", "readme.md"]`. `spot.toml` always goes. With no `share`, every file goes but the hidden ones and `tests`. |

A name your spot gives, such as the id of an action, a binding or an event, holds no dot. Each word with a dot is
Openspot's, such as `sheet.more`.

## The program

A spot runs as one of two things. A `.js` file runs inside the app; see
[Write it in JavaScript](../further/javascript.md). Any other program runs as the Mac runs it: a script with `#!`, or
a binary. Openspot builds no language.

A compiled spot names the command that makes its program in `build`, and `main` names the program it makes:

```text
main = "ports"
build = "swiftc -O ports.swift -o ports"
```

The `spot build` command and `openspot check spots` run `build` when a file of the folder is newer than the program. A
load never runs it, so run the build after each change:

```text
openspot spot build ports
```

A share ships the built program, so a Mac with no developer tools runs it. A fork runs the same `build`.

## Uses

Openspot's commands are its own actions, and a use lets your spot call some of them. People see your uses when they
add your spot. A command whose use is missing fails, and Openspot tells people once a day. `openspot check spots` fails
on a use it doesn't know, and the app refuses a spot that lists one.

| Use         | Lets your spot                                                                       |
| ----------- | ------------------------------------------------------------------------------------ |
| `app`       | Change Openspot itself: quit or update it, or change its theme, its keys or the menu bar. |
| `spots`     | Add, remove, change or run other spots, read their logs, and read or change their settings. |
| `screen`    | Take a picture or a recording of the screen.                                         |
| `windows`   | Read and move the windows of other apps.                                             |
| `color`     | Pick a colour on the screen.                                                         |
| `clipboard` | Copy and read the clipboard.                                                         |
| `paste`     | Type the clipboard into the front app.                                               |
| `calendar`  | Read and add events.                                                                 |
| `reminders` | Read, add and tick reminders.                                                        |
| `power`     | Keep the Mac awake with its lid closed.                                              |
| `timer`     | Add, list and remove its timers.                                                     |
| `timeline`  | Add to its own timeline and read it back, and run on its events also while the panel is closed. Only the person can pause the timeline or change how long it keeps; see [Keep a timeline](../remember/timeline.md). |
| `attachment` | Put a value in the panel's field when the panel opens or Tab picks its chip; see [Attach what people work on](../connect/attachments.md). |
| `read`      | Read what people work on: the front tab, the files selected in Finder and the selected text. |
| `browser`   | Open a page in a browser, and close the front tab of a browser.                      |
| `network`   | Reach the network, such as with `env.fetch`, which reads 32 MB at most.              |
| `interrupt` | Send a notification of the level `now`, which shows even during Focus; see [A notification](commands.md#a-notification). |
| `files`     | Write outside its data folder. No command needs it.                                  |

A program of the Mac, such as `open <url>`, isn't an `openspot` command, so it needs no use. [Uses](../../TRUST.md#uses)
lists each command that needs one, [What macOS gives Openspot](../../TRUST.md#what-macos-gives-openspot) the access of
macOS that each command needs, and [The sandbox](../../TRUST.md#the-sandbox) what `network` and `files` hold.

## Types

Each setting, input, output and value of an event takes one of these types. A field of a form draws one of them.

| Type       | A value is                                                          |
| ---------- | ------------------------------------------------------------------- |
| `text`     | Any text.                                                           |
| `number`   | A number, such as `4` or `2.5`.                                     |
| `url`      | An address with a scheme, such as `https://example.com`.            |
| `date`     | An ISO 8601 day or time, such as `2026-11-22` or `2026-11-22T09:00:00Z`. |
| `duration` | A number of seconds, 0 or more.                                     |
| `bool`     | `true` or `false`.                                                  |
| `choice`   | One of its `options`.                                               |
| `file`     | A path that starts with `/`.                                        |
| `secret`   | A text that Openspot keeps in the Keychain. Its form asks for 8 characters or more. |
| `attachment` | A link, a text or files, for an input: it comes as the lines of its kind, `url=`, `text=` or `file=` once for each file, as a row, a timeline entry and a chip write them. |
| `[<type>]` | A list of values of that type, such as `[file]`. It comes as one line for each value, with the key repeated. |

## [settings]

`name = "<type>"`, or `name = { ... }` with these keys, declares one choice people make in your spot's Settings.

| Key           | Type     | Is                                                   |
| ------------- | -------- | ---------------------------------------------------- |
| `type`        | text     | Its type. Required.                                  |
| `title`       | text     | The words of its row. The name, capitalised, by default. |
| `description` | text     | What it's for.                                       |
| `icon`        | text     | The icon of its row.                                 |
| `default`     | its type | The value until people choose one.                   |
| `options`     | [text]   | The values of a `choice`.                            |

A setting can't take a name that Openspot keeps for people: `icon`, `menubar`, `attachment`, `menu`, `open`, `float`, `search`,
`panel`, `tray`, any
`key.<action>`, `window`, or a name of Openspot's own settings, such as `slow`.

## [actions.\<id\>]

One table for each call your spot answers. Openspot runs `<script> <id>` with its inputs, and the caller waits for its
outputs, a failure, or exit code 4 when people close what it shows.

| Key              | Type              | Is                                                     |
| ---------------- | ----------------- | ------------------------------------------------------ |
| `title`          | text              | The words people run it by. With none, it runs only from a button, a view, a timer or another spot. |
| `icon`           | text              | Its icon.                                              |
| `dry-run`        | bool              | `true` runs it first as a read, which prints what it would do; see [Dry-run](#dry-run). |
| `confirm`        | text              | The words that ask people to press a second time, for an action with no `dry-run`. |
| `close`          | bool              | `false` keeps the panel open after it runs. The one action of a spot with a sheet runs on Return only when it closes the panel. |
| `takes`          | [text]            | The kinds of file it takes, such as `["png"]`, `["folder"]` or `["*"]`, when an input has the type `[file]`. |
| `offers`         | [text]            | `["attachments"]`: it shows only as a row for a chip, not in the search, the `⌘K` menu or the keys. See [Offer an action](../connect/attachments.md#offer-an-action). |
| `uses`           | [text]            | The [uses](#uses) that only this action needs, such as `["paste"]`. The spot opens without the access of such a use, and only the action waits for it. |
| `inputs.<name>`  | a type or a table | A value it takes.                                      |
| `outputs.<name>` | a type or a table | A value it gives back, as an `out.<name>=` line.       |

Files reach a spot one way: an action whose input has the type `[file]`, narrowed by `takes`, gets one
`input.<name>=` line for each file. People drop them on its card, or hand them on as a chip with Tab. When one action
takes them, a drop runs it at once. When several do, the ⌘K menu opens with only those actions and the files already
in it as a chip, and Return runs the first. A chip of a link goes to an input of the type
`url`, and a chip of a text to a `text`; see [How it takes it](../connect/attachments.md#how-it-takes-it).

An action can't be named for a word Openspot runs, such as `show`, `press` or `drag`.

### Dry-run

An action with `dry-run = true` runs first with `input.dry-run=true`. That run is a read: it changes nothing and prints
what the action would do. People see it, and Return runs the action for real. An agent runs it with `--dry-run`:

```text
openspot spot run cleanup purge --dry-run
```

Give it only to an act that can't be undone, such as `rm`. An act that can be undone, such as a move to the Trash,
just happens and names what it moved.

## An input

An input, an output or a value of an event takes a type alone, such as `url = "url"`, or a table with these keys.

| Key           | Type     | Default | Is                                                 |
| ------------- | -------- | ------- | -------------------------------------------------- |
| `type`        | text     |         | Its type. Required.                                |
| `required`    | bool     | `false` | Whether it can't be empty.                         |
| `default`     | its type | none    | The value it gets when it's given none. Not for a list. |
| `description` | text     | none    | What it is. A form shows it as the placeholder.    |
| `options`     | [text]   | none    | The values of a `choice`.                          |
| `pattern`     | text     | none    | A regular expression that each value must match. Only for a `url` or a `text`. |

## [descriptions]

Why the spot needs each of its uses, in its own words. Openspot shows the line when it asks you for the access of macOS
that the use needs, in place of a line about macOS.

```toml
uses = ["calendar"]

[descriptions]
calendar = "Reads the meeting you are in, to name the note."
```

A key is one of the spot's uses, or of an action's `uses`; any other fails the load.

## [bindings]

`name = { spot = "<id>" }` names one spot that your spot calls or hears, such as `picker = { spot = "snooze" }`. Your
spot reaches no other spot: it runs `<binding>.<action>` and hears `<binding>.<event>` only of a spot it binds. A name
holds no space and no dot. [Talk to another spot](commands.md#talk-to-another-spot) shows both ways.

## [events.\<name\>]

One table for each piece of news your spot sends with `openspot emit`. Each key of the table is one value of the event,
with its type or an input table. A name holds no space and no dot.

## [on]

When Openspot runs your spot by itself.

| Key                   | Value           | Runs                              | When                                                     |
| --------------------- | --------------- | --------------------------------- | -------------------------------------------------------- |
| `"<event>"`           | `true` or regex | `show`, or the event's own name   | When the event comes; see the next table.                |
| `"<binding>.<event>"` | `true`          | `<binding>.<event>`               | When a spot you bind sends the event.                    |
| `every`               | seconds         | `every`                           | Again and again while the spot shows, such as `every = 60`. |
| `schedule`            | [text]          | `schedule`                        | At each cron line, such as `"0 9 * * 1-5"`, shown or not. |
| `command`             | [text]          | `command`                         | When people type `/<word>` in the panel's search.        |
| `search`              | `true`          | `search`                          | As people type in the panel's search; see the next paragraph. |
| `"attachment.pick"`   | regex or `"browsers"` | `attachment.pick`           | In a source, when Tab first picks its chip in an open of the panel over an app whose bundle ID matches, or with `"browsers"` over any browser that Openspot reads; see [Attach what people work on](../connect/attachments.md). |
| `"cache.<name>"`      | an age          | `cache.<name>`                    | When a read of the cache `<name>` finds it missing or older than the age, such as `"1d"`; see [Keep a copy that goes old](../remember/cache.md). |

`search = true` says that your spot answers what people type. It gets `input.query` and decides itself: it prints
rows, or exits with nothing. Openspot calls a `.js` spot at each key, and sends each query over the link to a spot that
[stays](../further/staying.md). Any other program runs once typing pauses, for about 100 ms, with only the latest query,
and Openspot ends the run before it. So a spot that answers as people type is best a `.js` spot or one that stays, and
it can keep a small file in its [cache](../remember/cache.md) to read fast. Whether its answers show is the person's
switch, in your spot's Settings. To add the rows of your `show` to the search instead, write `"search"` in `places`:
Openspot indexes them, and runs nothing at each key.

A regex on an event, such as `"power.change" = "^battery$"`, runs your spot only when the event's value matches. `days` on
`calendar.change` or `reminders.change`, such as `"calendar.change" = { days = 30 }`, names the days ahead that your spot
reads, as `--days` of `openspot calendar events` does, where day 1 is today; `true` reaches 14 days. Openspot watches the most
days that any spot names.

## Events

| Event              | Runs    | Its `value`                      | Comes                                                     |
| ------------------ | ------- | -------------------------------- | --------------------------------------------------------- |
| `panel.open`       | `show`  | the bundle ID of the front app   | Each time the panel opens, and once when Openspot starts. |
| `sheet.open`       | `show`  | none                             | Each time your spot's sheet opens.                        |
| `spot.want`        | `show`  | none                             | When a card or the search first shows your spot in an open of the panel. |
| `sheet.text`       | itself  | the text                         | At each change of the text in your sheet's search field.  |
| `sheet.more`       | itself  | none                             | When people scroll your sheet's list near its end, with the last row's id as `after`. |
| `clipboard.change` | itself  | none                             | When the clipboard changes.                               |
| `app.front`        | itself  | its bundle ID                    | When another app comes to the front.                      |
| `app.update`       | itself  | its version                      | When Openspot has downloaded an update.                   |
| `access.change`    | itself  | the access, such as `screen`     | When an access of macOS turns on or off, once Openspot has read it before. |
| `app.launch`       | itself  | none                             | Once when Openspot starts.                                |
| `spot.install`     | itself  | none                             | Once when people install your spot from the Store, a `.spot` file or an `openspot://` link, after Openspot puts it on top of the panel and selects its card. Openspot opens its sheet or its window only when the handler runs `openspot spot open`, with its own id or any other. A sheet or a form open in the panel stays, and then the panel does not open on your spot. `openspot spot add`, New spot and the spots of a first launch send none. See [Set up after an install](../remember/settings.md#set-up-after-an-install). |
| `screen.wake`      | itself  | none                             | When the screen wakes.                                    |
| `system.load`      | itself  | none; `input.cpu` and `input.memory`, each a percent | Every 5 seconds while your spot shows. |
| `power.change`     | itself  | `ac`, `battery` or `ups`         | When the power source or the battery's percent changes.   |
| `disk.mount`       | itself  | its path                         | When a disk mounts.                                       |
| `device.connect`   | itself  | its name                         | When a USB device connects.                               |
| `calendar.change`  | itself  | none                             | When an event of your calendars, from yesterday through the days your spot names, changes. |
| `reminders.change` | itself  | none                             | When a reminder that is due through the days your spot names, or done since yesterday, changes. |

An event reaches your spot only while it shows, except `app.launch`, `app.update` and `spot.install`. Openspot's events
and the events of a spot you bind are heard the same way, in `[on]`.

## Handlers

Each trigger runs your script with a word that names it, such as `ports.sh press`. A handler runs in one of two modes.
A read prints a frame and changes nothing. An act may change the Mac, and Openspot keeps it in the timeline.

```text
   read: prints a frame, changes nothing          act: may change the Mac, kept in the timeline

   show  search  every  sheet.text  sheet.more    press  drag  command  schedule  setting.change
   cache.<name>  attachment.pick                  <action>  <event>  <binding>.<event>
   <action> with input.dry-run=true
```

| Word                 | Mode | Openspot calls it                                                       |
| -------------------- | ---- | ----------------------------------------------------------------------- |
| `show`               | read | When it needs what your spot shows, and on an event that runs `show`.   |
| `search`             | read | As people type in the panel's search, with `[on] search = true`.        |
| `every`              | read | Each `every` seconds while your spot shows.                             |
| `sheet.text`         | read | At each change of your sheet's search field.                            |
| `sheet.more`         | read | When your sheet's list is scrolled near its end.                        |
| `cache.<name>`       | read | When the cache `<name>` is missing or old.                              |
| `attachment.pick`    | read | When Tab first picks your source's chip.                                |
| `<action>`, dry-run  | read | Before an action with `dry-run = true` runs for real.                   |
| `press`              | act  | When people press a row with no `action=`.                              |
| `drag`               | act  | When people drag rows that have a `file` out.                           |
| `command`            | act  | At `/<word>` in the panel's search.                                     |
| `schedule`           | act  | At each cron line.                                                      |
| `<action>`           | act  | When people, a button, a field, a row's `action=`, a timer or another spot run it. A button or a field with no `action=` runs its own id. |
| `<event>`, `<binding>.<event>` | act | When an event of `[on]` comes that doesn't run `show`.         |
| `setting.change`     | act  | When `openspot setting change <name>` runs, with the setting's name as `input.name`, for a setting that isn't a `secret` and has no `options`. |

A command that changes the Mac fails in a read. A reaction to an event may call the actions of a spot it binds, run the
commands its uses allow and write its own data. It opens a sheet or a form only when a person's act started its chain,
such as an install (`spot.install`) or a press in another spot. A reaction to the Mac, a timer or a schedule never opens
one; it runs the `notify` command with a [level](commands.md#a-notification). [What each word gets](blocks.md#what-each-word-gets) lists the inputs of each word.

Every run has a time limit. `show` has 10 seconds to print its first block, and every other run has 60 seconds. A run
that waits on people, such as a form, has none.

## The app's own keys

`edits`, `starts`, `[scripts.<name>]`, and `offers`, `shortcut` and `when` in an action, work only in
Openspot's own spots, except `offers = ["attachments"]`; see [The app's own words](../../core/AGENTS.md#the-apps-own-words).
