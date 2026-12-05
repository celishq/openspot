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

A spot is a folder in `~/.config/openspot/spots`, such as `ports.spot`. Its id is the [`id`](#keys) key, or the folder's name without `.spot` when
it has none. The folder holds 64 MB at most by default. A share sends every file of the folder but the hidden ones and `tests/`, and holds 25 MB at most by default;
see [Share your spot](../further/share.md).

| File             | Is                                                                                  |
| ---------------- | ----------------------------------------------------------------------------------- |
| `spot.toml`      | This file. Required.                                                                |
| `<name>.<ext>`   | The program that [`main`](#keys) names, such as `ports.sh`, `ports.js` or a binary. Required. |
| `readme.md`      | The page the Store shows about your spot.                                           |
| `samples/`       | Frames of what your spot shows, with made-up data, for the Store; see [Show it in the Store](../build-and-check-a-spot.md#show-it-in-the-store). |

People choose where your spot shows, as [Choose where a spot shows](../../MANUAL.md#choose-where-a-spot-shows) says.

## Keys

Each key of the top level, before the first table. A key that is left out takes its default.

| Key        | Type   | Default            | Is                                                                     |
| ---------- | ------ | ------------------ | ---------------------------------------------------------------------- |
| `protocol` | number | `1`                | The version of the protocol the spot is written for. Openspot refuses a spot of a newer major version and asks people to update Openspot. |
| `main`     | text   | none: required     | The program that runs, such as `"ports.sh"`; see [The program](#the-program). |
| `build`    | text   | none               | The command line that makes the program `main` names, run by `/bin/sh` in the spot's folder, such as `"make"`. A shared program must be a universal binary; see [The program](#the-program). |
| `title`    | text   | the folder's name  | The name of the spot.                                                  |
| `icon`     | text   | none               | An SF Symbol, an emoji, an image file of the folder, or a colour as `#rrggbb`, which shows as a square of it. |
| `detail`   | text   | none               | The line under the title.                                              |
| `size`     | text   | `"small"`          | The size its card starts at: `"small"`, `"wide"`, `"square"`, `"strip"` or `"large"`. People can change it in Arrange. |
| `keywords` | [text] | `[]`               | More words that find the spot in the panel's search.                   |
| `places`   | [text] | `["card"]`         | The [places](../../SPOTS.md#places) people can turn on: `"card"`, a card on the panel, which starts there, `"search"`, its rows in the panel's search, and `"menubar"`, the menu bar, which starts off until people turn it on. A spot with no `"card"` is not in Arrange, and search finds it by its name only when it has an action with a `title`. With `"search"` alone, search shows its rows and not itself. People can still take it out of each place in Settings, and pick there whether its sheet shows in the panel, in a window or in a float. |
| `stay`     | bool   | `false`            | Whether the script keeps running and gets each word on stdin. Not for a `.js` spot. |
| `files`    | [text] | `[]`               | The only folders it writes to outside its data folder, such as `["~/.npm/_cacache"]`, or `["~"]` for anywhere. People change the list in its Settings, and the spot gets each folder as a `setting.files=` line. See [Write only to some folders](../remember/settings.md#write-only-to-some-folders). |
| `state`    | text   | none               | `"draft"` while the spot is built: it loads for `openspot check`, `openspot render` and `openspot spot run`, but shows nowhere, runs nothing by itself, and `spot open` refuses it. Remove it when the spot works. |
| `views`    | [text] | `[]`               | The SwiftUI files that draw its own kinds of block. `["week.swift"]` makes the kind `week`. A view's name has no dot. Openspot builds each, since it draws inside the app. |
| `id`       | text   | the folder's name  | The id of the spot, which people never see. Openspot writes it on the spot's first share. A spot keeps its id when its folder is renamed; see [The .spot file](spot-file.md). |

The commands of Openspot that the spot may call are the table [`[uses]`](#uses).

A name your spot gives, such as the id of an action, a binding or an event, holds no dot and is none of the
[reserved words](#reserved-words). Each word with a dot that Openspot calls starts with `openspot.`, such as
`openspot.sheet.more`.

## The program

A spot runs as one of two things. A `.js` file runs inside the app; see
[Write it in JavaScript](../further/javascript.md). Any other program runs as the Mac runs it: a script with `#!`, or
a binary. Openspot builds no language.

A compiled spot names the command that makes its program in `build`, and `main` names the program it makes:

```text
main = "ports"
build = "make"
```

The `spot build` command and `openspot check spots` run `build` when a file of the folder is newer than the program. A
load never runs it, so run the build after each change:

```text
openspot spot build ports
```

A share ships the built program, so a Mac with no developer tools runs it. The program is a universal binary, for Apple
and Intel, and a share of a program built for one CPU type fails. A share also holds the source of the program and of
each view, and `openspot check spots` fails on a program whose source is missing. A fork runs the same `build`.

## [uses]

Openspot's commands are its own actions, and a use lets your spot call some of them. Each key of `[uses]` is one use,
and its value is why your spot needs it, in its own words:

```text
[uses]
timer = "Reminds you at the time you pick."
calendar = "Reads the meeting you are in, to name the note."
```

People see your uses when they add your spot. A command whose use is missing fails, and Openspot tells people once a
day. `openspot check spots` fails on a use it doesn't know, and the app refuses a spot that lists one.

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
| `context`   | Read what people work on: the front tab, the files selected in Finder and the selected text. |
| `browser`   | Open a page in a browser, and close the front tab of a browser.                      |
| `network`   | Reach the network, such as with `env.fetch`, which reads 32 MB at most by default.   |

A program of the Mac, such as `open <url>`, isn't an `openspot` command, so it needs no use. [Uses](../../TRUST.md#uses)
lists each command that needs one, [What macOS gives Openspot](../../TRUST.md#what-macos-gives-openspot) the access of
macOS that each command needs, and [The sandbox](../../TRUST.md#the-sandbox) what `network` and the `files` key hold.

### Descriptions

The value of a use is its description. Openspot shows it when it asks people for the access of macOS that the use
needs, in place of a line about macOS.

## Types

Each setting, input, output and value of an event takes one of these types. A [field](blocks.md#fields) takes one of
them too.

| Type       | A value is                                                          |
| ---------- | ------------------------------------------------------------------- |
| `text`     | Any text.                                                           |
| `number`   | A number, such as `4` or `2.5`.                                     |
| `url`      | An address with a scheme, such as `https://example.com`.            |
| `date`     | An ISO 8601 day or time, such as `2026-11-22` or `2026-11-22T09:00:00Z`. |
| `duration` | A number of seconds, 0 or more.                                     |
| `bool`     | `true` or `false`.                                                  |
| `choice`   | One of its `options`. `[choice]` takes several.                     |
| `file`     | A path that starts with `/`.                                        |
| `secret`   | A text that Openspot keeps in the Keychain. Its form asks for 8 characters or more. |
| `shortcut` | A key with its modifiers, such as `cmd+shift+k`, which people record.  |
| `attachment` | A link, a text or files, for an input. An input named `page` comes as `input.page.url`, `input.page.text`, or `input.page.file` once for each file. |
| `[<type>]` | A list of values of that type, such as `[file]`. It comes as one line for each value, with the key repeated. |

## [settings]

`name = "<type>"`, or `name = { ... }` with these keys, declares one choice people make in your spot's Settings.

| Key           | Type     | Default                  | Is                                   |
| ------------- | -------- | ------------------------ | ------------------------------------ |
| `type`        | text     | none: required           | Its type.                            |
| `title`       | text     | the name, capitalised    | The words of its row.                |
| `description` | text     | none                     | What it's for.                       |
| `icon`        | text     | none                     | The icon of its row.                 |
| `default`     | its type | none                     | The value until people choose one.   |
| `options`     | [text]   | none                     | The values of a `choice`.            |

A setting can't take a [reserved name](#reserved-words).

## [actions.\<id\>]

One table for each call your spot answers. Openspot runs `<script> <id>` with its inputs, and the caller waits for its
outputs, a failure, or exit code 4 when people close what it shows. An action with no inputs is one line:

```text
[actions.trash]
```

Each word that a press runs is an action declared here: the `action=` of a button, a field or a row, the id of a button
or a field with no `action=`, and each `spot.send` of a view. `openspot check spots` fails on a word that isn't
declared. `press`, which a selected block with no `action=` runs, needs no table.

| Key              | Type              | Default        | Is                                     |
| ---------------- | ----------------- | -------------- | -------------------------------------- |
| `title`          | text              | none           | The words people run it by. With none, it runs only from a button, a view, a timer or another spot. |
| `detail`         | text              | none           | One line under its `title`, shown in the ⌘K menu and the search, and given to agents by `openspot spot actions`. |
| `icon`           | text              | the spot's icon | Its icon.                             |
| `dry-run`        | bool              | `false`        | `true` runs it first as a read, which prints what it would do; see [Dry-run](#dry-run). |
| `confirm`        | text              | none           | The words that ask people to press a second time, for an action with no `dry-run`. |
| `close`          | bool              | `true`         | `false` keeps the panel open after it runs. The one action of a spot with a sheet runs on Return only when it closes the panel. |
| `takes`          | [text]            | none           | The kinds of file it takes, such as `["png"]`, `["folder"]` or `["*"]`, when an input has the type `[file]`. |
| `offers`         | [text]            | none           | `["attachments"]`: it shows only as a row for a chip, not in the search, the `⌘K` menu or the keys. See [Offer an action](../connect/attachments.md#offer-an-action). |
| `uses`           | table             | none           | The [uses](#uses) that only this action needs, in the shape of `[uses]`, such as `{ paste = "Types the date into your app." }`. The spot opens without the access of such a use, and only the action waits for it. |
| `inputs.<name>`  | a type or a table | none           | A value it takes.                      |
| `outputs.<name>` | a type or a table | none           | A value it gives back, as a key of its [`out=` answer](protocol.md#the-answer). |

Files reach a spot one way: an action whose input has the type `[file]`, narrowed by `takes`, gets one
`input.<name>=` line for each file. People drop them on its card, or hand them on as a chip with Tab. When one action
takes them, a drop runs it at once. When several do, the ⌘K menu opens with only those actions and the files already
in it as a chip, and Return runs the first. A chip of a link goes to an input of the type
`url`, and a chip of a text to a `text`; see [How it takes it](../connect/attachments.md#how-it-takes-it).

### Dry-run

An action with `dry-run = true` runs first with `input.openspot.dry-run=true`. That run is a read: it changes nothing and prints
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

## [bindings]

`name = { spot = "<id>" }` names one spot that your spot calls or hears, such as `picker = { spot = "snooze" }`. Your
spot reaches no other spot: it runs `<binding>.<action>` and hears `<binding>.<event>` only of a spot it binds. A name
holds no space and no dot, and is not `openspot` or another of the [reserved words](#reserved-words);
`openspot check spots` fails on one that is. [Talk to another spot](commands.md#talk-to-another-spot) shows both ways.

## [events.\<name\>]

One table for each piece of news your spot sends with `openspot emit`. Each key of the table is one value of the event,
with its type or an input table. A name holds no space and no dot.

## [on]

When Openspot runs your spot by itself.

| Key                   | Value           | Default | Runs                     | When                                       |
| --------------------- | --------------- | ------- | ------------------------ | ------------------------------------------ |
| `"openspot.<event>"`  | `true` or regex | off     | `show`, or the event's own word | When the event comes; see [Words Openspot calls](#words-openspot-calls). |
| `"<binding>.<event>"` | `true`          | off     | `<binding>.<event>`      | When a spot you bind sends the event.      |
| `every`               | seconds         | off     | `every`                  | Again and again while the spot shows, such as `every = 60`. |
| `schedule`            | [text]          | none    | `schedule`               | At each cron line, such as `"0 9 * * 1-5"`, shown or not. |
| `command`             | [text]          | none    | `command`                | When people type `/<word>` in the panel's search. |
| `search`              | `true`          | off     | `search`                 | As people type in the panel's search; see the next paragraph. |
| `"openspot.attachment.pick"` | regex or `"browsers"` | off | `openspot.attachment.pick` | In a source, when Tab first picks its chip in an open of the panel over an app whose bundle ID matches, or with `"browsers"` over any browser that Openspot reads; see [Attach what people work on](../connect/attachments.md). |
| `"openspot.cache.<name>"` | an age      | none    | `openspot.cache.<name>`  | When a read of the cache `<name>` finds it missing or older than the age, such as `"1d"`; see [Keep a copy that goes old](../remember/cache.md). |

`search = true` says that your spot answers what people type. It gets `input.openspot.query` and decides itself: it prints
rows, or exits with nothing. Openspot calls a `.js` spot at each key, and sends each query over the link to a spot that
[stays](../further/staying.md). Any other program runs once typing pauses, for about 100 ms by default, with only the latest query,
and Openspot ends the run before it. So a spot that answers as people type is best a `.js` spot or one that stays, and
it can keep a small file in its [cache](../remember/cache.md) to read fast. Whether its answers show is the person's
switch, in your spot's Settings. To add the rows of your `show` to the search instead, write `"search"` in `places`:
Openspot indexes them, and runs nothing at each key.

A regex on an event, such as `"openspot.power.change" = "^battery$"`, runs your spot only when the event's value matches. `days` on
`openspot.calendar.change` or `openspot.reminders.change`, such as `"openspot.calendar.change" = { days = 30 }`, names the days ahead that your spot
reads, as `--days` of `openspot calendar events` does, where day 1 is today; `true` reaches 14 days. Openspot watches the most
days that any spot names.

## Words Openspot calls

Openspot runs your script with a word, such as `ports.sh press`. Each word runs in one of two modes. A read prints a
frame and changes nothing, and a command that changes the Mac fails in it. An act may change the Mac, and the Timeline
keeps it. The mode follows the word: an event that runs `show` is a read, and a reaction that runs its own handler is an
act. [What each word gets](protocol.md#what-each-word-gets) lists the inputs of each.

| Word                 | Mode | Comes                                                                   |
| -------------------- | ---- | ----------------------------------------------------------------------- |
| `show`               | read | When Openspot needs what your spot shows, and on each event below that runs `show`. |
| `openspot.panel.open`         | read | Runs `show` each time the panel opens, and once when Openspot starts.   |
| `openspot.sheet.open`         | read | Runs `show` each time your spot's sheet opens.                          |
| `openspot.spot.want`          | read | Runs `show` when a card or the search first shows your spot in an open of the panel. |
| `search`             | read | As people type in the panel's search, with `[on] search = true`.        |
| `every`              | read | Each `every` seconds while your spot shows.                             |
| `openspot.sheet.text`         | read | At each change of the text in your sheet's search field.                |
| `openspot.sheet.more`         | read | When people scroll your sheet's list near its end.                      |
| `openspot.cache.<name>`       | read | When a read finds the cache `<name>` missing or old.                    |
| `openspot.attachment.pick`    | read | When Tab first picks your source's chip.                                |
| `<action>`, dry-run  | read | Before an action with `dry-run = true` runs for real.                   |
| `press`              | act  | When people press a selected block with no `action=`, of any kind.      |
| `drag`               | act  | When people drag rows that have a `file` out.                           |
| `command`            | act  | At `/<word>` in the panel's search.                                     |
| `schedule`           | act  | At each cron line, shown or not.                                        |
| `<action>`           | act  | When people, a button, a field, a row's `action=`, a view, a timer or another spot run it. |
| `openspot.setting.change`     | act  | When `openspot setting change <name>` runs, for a setting that isn't a `secret` and has no `options`. |
| `openspot.clipboard.change`   | act  | When the clipboard changes.                                             |
| `openspot.app.front`          | act  | When another app comes to the front.                                    |
| `openspot.app.update`         | act  | When Openspot has downloaded an update.                                 |
| `openspot.app.launch`         | act  | Once when Openspot starts.                                              |
| `openspot.access.change`      | act  | When an access of macOS turns on or off, once Openspot has read it before. |
| `openspot.spot.install`       | act  | Once when people install your spot from the Store, a `.spot` file or an `openspot://` link, after Openspot puts it on top of the panel and selects its card. Openspot opens its sheet or its window only when the handler runs `openspot spot open`, with its own id or any other. A sheet or a form open in the panel stays, and then the panel does not open on your spot. `openspot spot add`, New spot and the spots of a first launch send none. See [Set up after an install](../remember/settings.md#set-up-after-an-install). |
| `openspot.screen.wake`        | act  | When the screen wakes.                                                  |
| `openspot.system.load`        | act  | Every 5 seconds by default.                                             |
| `openspot.power.change`       | act  | When the power source or the battery's percent changes.                 |
| `openspot.disk.mount`         | act  | When a disk mounts.                                                     |
| `openspot.device.connect`     | act  | When a USB device connects.                                             |
| `openspot.calendar.change`    | act  | When an event of your calendars, from yesterday through the days your spot names, changes. |
| `openspot.reminders.change`   | act  | When a reminder that is due through the days your spot names, or done since yesterday, changes. |
| `<binding>.<event>`  | act  | When a spot you bind sends the event.                                   |

An event of the Mac reaches your spot only while it shows, except `openspot.app.launch`, `openspot.app.update`, `openspot.spot.install`, and every
event for a spot with the use `timeline`. An event of a spot you bind always comes. Openspot's events and the events of a
spot you bind are heard the same way, in `[on]`.

A reaction to an event may call the actions of a spot it binds, run the commands its uses allow and write its own data.
It opens a sheet or a form only when a person's act started its chain, such as an install (`openspot.spot.install`) or a press in
another spot. A reaction to the Mac, a timer or a schedule never opens one; it runs the
[`notify` command](commands.md#a-notification).

## Reserved words

Openspot keeps these words. Your spot's actions, bindings, events and settings take none of them, and
`openspot check spots` fails on one that does.

| Kind              | Words                                                                                  |
| ----------------- | -------------------------------------------------------------------------------------- |
| Handler words     | `show`, `press`, `search`, `every`, `schedule`, `drag`, `command`                       |
| Prefix            | `openspot`: each other word Openspot calls starts with `openspot.`, such as `openspot.panel.open`. A binding can't be named `openspot`. |
| Keys              | `openspot`, which holds each input Openspot adds, and `data`, which holds your keys on a row |
| Setting names     | `icon`, `menubar`, `attachment`, `menu`, `open`, `float`, `search`, `panel`, `tray`, `window`, `files`, any `key.<action>`, and each name of Openspot's own settings, such as `slow` |

The handler words are Openspot's only words without a dot. A later version adds a word only under `openspot.`.

## The app's own keys

`edits`, `starts`, `[scripts.<name>]`, and `offers`, `shortcut` and `when` in an action, work only in
Openspot's own spots, except `offers = ["attachments"]`; see [The app's own words](../../core/AGENTS.md#the-apps-own-words).
