# spot.toml

`spot.toml` names your spot and says what it adds. A key Openspot doesn't know keeps the spot from loading, and
`openspot check spots` names it. `openspot schema` prints the JSON Schema of the file, for your editor.

## The folder

A spot is a folder in `~/.config/openspot/spots`, such as `ports.spot`. Its id is the folder's name without `.spot`,
and it holds 64 MB at most. A spot you share holds 25 MB at most; see
[Share your spot](../further/share.md).

| File             | Is                                                                                  |
| ---------------- | ----------------------------------------------------------------------------------- |
| `spot.toml`      | This file. Required.                                                                |
| `<name>.<ext>`   | The script, named like the folder, such as `ports.sh` or `ports.js`. Required.      |
| `readme.md`      | The page the Store shows about your spot.                                           |
| `samples/`       | Frames of what your spot shows, with made-up data, for the Store; see [Show it in the Store](../build-and-check-a-spot.md#show-it-in-the-store). |

People choose where your spot shows, as [Choose where a spot shows](../../MANUAL.md#choose-where-a-spot-shows) says.

## Keys

Each key of the top level, before the first table.

| Key        | Type   | Is                                                                                         |
| ---------- | ------ | ------------------------------------------------------------------------------------------ |
| `title`    | text   | The name of the spot. The folder's name by default.                                        |
| `icon`     | text   | An SF Symbol, an emoji, an image file of the folder, or a colour as `#rrggbb`, which shows as a square of it. |
| `detail`   | text   | The line under the title.                                                                  |
| `size`     | text   | The size its card starts at: `"small"`, `"wide"`, `"square"`, `"strip"` or `"large"`. With no `size`, it is `"wide"`. People can change it in Arrange. |
| `keywords` | [text] | More words that find the spot in the panel's search.                                       |
| `query`    | text   | The text the field of its sheet holds when the sheet opens, such as `spot:clipboard `. An opener's own text, such as `--query` of `openspot spot open`, comes first. |
| `uses`     | [text] | What it needs from the Mac; see [Uses](#uses).                                             |
| `fetch-limit` | text | The most that one `env.fetch` of the spot reads, such as `"16MB"`, up to `"32MB"`. `"2MB"` by default. |
| `pages`    | [text] | The routes the spot may show, where `*` stands for any text, such as `["photo/*"]`.        |
| `places`   | [text] | Where it shows: `"grid"`, a card people can put on the grid, which starts there, `"search"`, its rows in the panel's search, `"menubar"`, the menu bar, and `"window"`, a window or a float of its sheet, which needs a sheet. The menu bar and the window start off until people turn them on. With no `places`, it is `["grid"]`; A spot with no `"grid"` is not in Arrange, and search finds it by its name only when it has an action with a `title`; with `"search"` alone, search shows its rows and not itself. People can still take it out of each place in Settings. |
| `answers`  | text   | Where its answers show in the panel's search: `"last"`, under the others, or `"card"`, as the card of the frame's value. First by default. It needs `search` in `[on]`. |
| `stay`     | bool   | Whether the script keeps running and gets each word on stdin. Not for a `.js` spot.         |
| `writes`   | [text] | The only folders it writes to, such as `["~/.npm/_cacache"]`; see [Write only to some folders](../remember/settings.md#write-only-to-some-folders). |
| `state`    | text   | `"draft"` while the spot is built: it loads for `openspot check`, `openspot render` and `openspot spot run`, but shows nowhere, runs nothing by itself, and `spot open` refuses it. Remove it when the spot works. |
| `source`   | [text] | More Swift files or folders of a Swift spot.                                               |
| `views`    | [text] | The SwiftUI files that draw its own kinds of block, such as `["week.swift"]`.              |
| `id`       | text   | The lasting id of the spot, which Openspot writes on its first share. Keep it when you rename the folder; see [The .spot file](spot-file.md). |
| `share`    | [text] | The files and folders that a share sends, such as `["ports.sh", "readme.md"]`. `spot.toml` always goes. With no `share`, every file goes but the hidden ones and `tests`. |

## Uses

Each use lets your spot run some `openspot` commands. People see your uses when they add your spot. A command whose use
is missing fails, and Openspot tells people once a day.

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
| `power`     | Keep the Mac awake with its lid closed, and run before the Mac sleeps.               |
| `bluetooth` | Find Bluetooth LE devices, and read and write their values, such as a lamp's.        |
| `display`   | List the displays, and turn one off and on.                                          |
| `timer`     | Add, list and remove its timers.                                                     |
| `timeline`  | Add to its own timeline and read it back, and run on its events also while the panel is closed. Only the person can pause the timeline or change how long it keeps; see [Keep a timeline](../remember/timeline.md). |
| `attachment` | Put a value in the panel's field when the panel opens or Tab picks its chip; see [Attach what people work on](../connect/attachments.md). |
| `read`      | Read what people work on: the front tab, the files selected in Finder and the selected text. |
| `browser`   | Open a page in a browser, and close the front tab of a browser.                      |
| `network`   | Reach the network, such as with `env.fetch`.                                         |
| `files`     | Write outside its data folder. No command needs it.                                  |

A program of the Mac, such as `open <url>`, isn't an `openspot` command, so it needs no use. [Uses](../../TRUST.md#uses)
lists each command that needs one, [What macOS gives Openspot](../../TRUST.md#what-macos-gives-openspot) the access of
macOS that each command needs, and [The sandbox](../../TRUST.md#the-sandbox) what `network` and `files` hold.

## Types

Each setting, input, output and value of an event takes one of these types.

| Type       | A value is                                                          |
| ---------- | ------------------------------------------------------------------- |
| `text`     | Any text.                                                           |
| `number`   | A number, such as `4` or `2.5`.                                     |
| `bool`     | `true` or `false`.                                                  |
| `date`     | An ISO 8601 day or time, such as `2026-11-22` or `2026-11-22T09:00:00Z`. |
| `duration` | A number of seconds, 0 or more.                                     |
| `url`      | An address with a scheme, such as `https://example.com`.            |
| `file`     | A path that starts with `/`.                                        |
| `path`     | A path that starts with `/`, of a file the person keeps on disk. An input of a `path` skips a copy that Openspot holds, such as a copied picture, whose path means nothing to people. |
| `secret`   | A text that Openspot keeps in the Keychain. Its form asks for 8 characters or more. |
| `choice`   | One of its `options`.                                               |
| `attachment` | A link, a text or files, for an input: it comes as the lines of its kind, `url=`, `text=` or `file=` once for each file, as a row, a timeline entry and a chip write them. |
| `[<type>]` | A list of values of that type, such as `[file]`, one line for each. |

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
`grid`, `enabled`, `global`, `tray`, any
`key.<action>`, `window`, or a name of Openspot's own settings, such as `slow`.

## [actions.\<id\>]

One table for each thing your spot does by name. Openspot runs `<script> <id>` with its inputs.

| Key              | Type              | Is                                                     |
| ---------------- | ----------------- | ------------------------------------------------------ |
| `title`          | text              | The words people run it by. With none, it runs only from a button, a view, a timer or another spot. |
| `icon`           | text              | Its icon.                                              |
| `confirm`        | text              | The words that ask people to press a second time.      |
| `close`          | bool              | `false` keeps the panel open after it runs. The one action of a spot with a sheet runs on Return only when it closes the panel. |
| `takes`          | [text]            | The [types](blocks.md#items) of value it takes from a chip or a row, such as `["image"]`. An input of type `url` takes a `link`, `text` a `text`, and `file` any file. |
| `offers`         | [text]            | `["attachments"]`: it shows only as a row for a chip, not in the search, the `⌘K` menu or the keys. See [Offer an action](../connect/attachments.md#offer-an-action). |
| `uses`           | [text]            | The [uses](#uses) that only this action needs, such as `["paste"]`. The spot opens without the access of such a use, and only the action waits for it. |
| `inputs.<name>`  | a type or a table | A value it takes.                                      |
| `outputs.<name>` | a type or a table | A value it gives back, as an `out.<name>=` line.       |

An action can't be named for a word Openspot runs, such as `show`, `press` or `drag`.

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

`name = { spot = "<id>" }` names one spot that your spot runs or listens to, such as
`picker = { spot = "snooze" }`. A name holds no space and no dot.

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
| `search`              | regex           | `search`                          | For each text of the panel's search that matches. To add your rows to the search, write `"search"` in `places`. |
| `drop`                | [text]          | `drop`                            | When people drop a file of a kind on your card, such as `png`, `folder` or `*`, or hand it a file chip with Tab. A [chip](../connect/attachments.md#how-it-takes-it) of a `url` or a `text` goes to an action. |
| `"attachment.pick"`   | regex or `"browsers"` | `attachment.pick`           | In a source, when Tab first picks its chip in an open of the panel over an app whose bundle ID matches, or with `"browsers"` over any browser that Openspot reads; see [Attach what people work on](../connect/attachments.md). |
| `"cache.<name>"`      | an age          | `cache.<name>`                    | When a read of the cache `<name>` finds it missing or older than the age, such as `"1d"`; see [Keep a copy that goes old](../remember/cache.md). |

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
| `app.launch`       | itself  | none                             | Once when Openspot starts.                                |
| `spot.install`     | itself  | none                             | Once when people install your spot from the Store, a `.spot` file or an `openspot://` link, after Openspot puts it on top of the grid and selects its card. Openspot opens its sheet or its window only when the handler runs `openspot spot open`, with its own id or any other. A sheet or a form open in the panel stays, and then the panel does not open on your spot. `openspot spot add`, New spot and the spots of a first launch send none. See [Set up after an install](../remember/settings.md#set-up-after-an-install). |
| `screen.wake`      | itself  | none                             | When the screen wakes.                                    |
| `system.load`      | itself  | `cpu=<percent> memory=<percent>` | Every 5 seconds while your spot shows.                    |
| `power.change`     | itself  | `ac`, `battery` or `ups`         | When the power source or the battery's percent changes.   |
| `disk.mount`       | itself  | its path                         | When a disk mounts.                                       |
| `device.connect`   | itself  | its name                         | When a USB device connects.                               |
| `calendar.change`  | itself  | none                             | When an event of your calendars, from yesterday through the days your spot names, changes. |
| `reminders.change` | itself  | none                             | When a reminder that is due through the days your spot names, or done since yesterday, changes. |
| `mac.sleep`        | itself  | none                             | Before the Mac sleeps. The sleep waits for the run, 6 seconds at most. Needs `power` in `uses`. |
| `mac.wake`         | itself  | none                             | When the Mac wakes in full.                               |
| `display.sleep`    | itself  | its name                         | When a display goes dark: asleep, unplugged or turned off. |
| `display.wake`     | itself  | its name                         | When a display lights and a person is there.              |

An event reaches your spot only while it shows, except `app.launch`, `app.update`, `spot.install` and the last four. Those four run
your spot shown or not, and their run can change the Mac; see
[Act when the Mac sleeps or a display changes](../react/mac-events.md#act-when-the-mac-sleeps-or-a-display-changes).

## The app's own keys

`edits`, `starts`, `[scripts.<name>]`, and `offers`, `shortcut` and `when` in an action, work only in
Openspot's own spots, except `offers = ["attachments"]`; see [The app's own words](../../core/AGENTS.md#the-apps-own-words).
