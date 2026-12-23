# spot.toml

`spot.toml` describes your spot: its program, its name, what it may use, and what it offers.
[Your first spot](../first-spot.md) writes one.

A spot that uses most parts of the file looks like this:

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

The file has these parts:

| Part                              | Holds                                     |
| --------------------------------- | ----------------------------------------- |
| [Keys](#keys)                     | The program, the name and the look.       |
| [`[uses]`](#uses)                 | The commands of Openspot it may call.     |
| [`[settings]`](#settings)         | The choices people make for it.           |
| [`[actions.<id>]`](#actionsid)    | What it does when people ask.             |
| [`[bindings]`](#bindings)         | The other spots it calls or hears.        |
| [`[events.<name>]`](#eventsname)  | The events it sends.                      |
| [`[on]`](#on)                     | When it runs on its own.                  |
| [`[authors]`](#authors)           | Who else may publish it.                  |

[`openspot schema`](commands-build.md#schema) prints its JSON Schema for your editor. The schema doesn't know a table
in `[uses]`, `skip-while-hidden` or `{ days = 30 }`, so an editor may mark them wrong, but Openspot takes them. Openspot
skips a key it doesn't know; see [Versions](protocol.md#versions).

## The folder

A spot is a folder in `~/.config/openspot/spots`, such as `ports.spot`. It holds `spot.toml` and the program that
`main` names.

It may also hold:

- [`readme.md`](#readmemd), the spot's page in the Store.
- [`samples/`](#samples), the pictures of that page.

The spot's id is its [`id`](#id) key, or else the folder's name without `.spot`.

Each part has a limit:

- `spot.toml` holds 64 KB at most.
- The folder holds 64 MB at most.
- A share holds 25 MB at most. It sends every file except hidden ones and `tests/`; see
  [Share your spot](../further/share.md).

### readme.md

Markdown. Default: none.

The page people read in the Store and before they add the spot. [Write its page](../further/share.md#write-its-page)
shows one.

- It takes headings, **bold**, _italics_, `code`, links, lists, quotes, code blocks, tables and rules.
- An image line shows an image or a video, from the folder or the web.
- A first heading that repeats the spot's name is left out.
- People can select the words, and Copy takes the whole readme as you wrote it.
- The Store shows [`detail`](#detail) under the name, and the samples beside the page.

### samples/

Frame files. Default: none.

The frames the Store draws for the spot, with made-up data, such as `samples/1-sunny-morning.frame`. See
[Show it in the Store](../further/share.md#show-it-in-the-store).

- It holds 2 to 4 samples.
- The number orders them, and the words after it are the caption.
- The Store shows the first as the card.
- Openspot draws a sample and runs none of the spot's code.

## Keys

These keys go at the top of the file, before the first table. Only `main` is required.

| Key                              | Type         | Default           | What it does                                                                     |
| -------------------------------- | ------------ | ----------------- | -------------------------------------------------------------------------------- |
| <a id="main"></a>`main`          | Text         | Required          | The program that runs, such as `"ports.sh"`, or the address of a server that runs it. See [The program](#the-program). |
| <a id="title"></a>`title`        | Text         | The folder's name | The spot's name, on its card and in the search.                                  |
| <a id="icon"></a>`icon`          | Text         | None              | An SF Symbol, an emoji, a [logo](logos.md), an image file of the folder, or a colour as `#rrggbb`. Openspot draws it as a square. |
| <a id="detail"></a>`detail`      | Text         | None              | The line under the title.                                                        |
| <a id="size"></a>`size`          | Text, or a list of texts | `"wide"` | The card's first size: `"small"` is one cell, `"wide"` two side by side, `"square"` two by two, `"strip"` four in a row and `"large"` four by two. People change it in Arrange. A list, such as `["strip", "large"]`, gives the only sizes that Arrange offers, and its first is the first size. [`rows`](blocks.md#the-head) on the frame sets the card's height. |
| <a id="keywords"></a>`keywords`  | List of text | None              | More words that find the spot in the panel's search.                             |
| <a id="places"></a>`places`      | List of text | `["card"]`        | The places people can turn on: `"card"`, `"search"` and `"menubar"`.             |
| <a id="stay"></a>`stay`          | Bool         | `false`           | `true` keeps the program running, and it gets each word on stdin; see [Keep your spot running](../further/staying.md). A `.js` spot can't stay, and neither can a spot with `files`. |
| <a id="files"></a>`files`        | List of text | None              | The only folders of yours the spot reads and writes, besides its own folders and what people give it, each starting with `/` or `~`. `["~"]` is your whole home folder. Your spot gets each one as a `setting.files=` line. See [Reach only some folders](../connect/the-mac.md#reach-only-some-folders). |
| <a id="build"></a>`build`        | Text         | None              | The command line that makes `main`, such as `"make"`. See [The program](#the-program). |
| <a id="views"></a>`views`        | List of text | None              | The SwiftUI files that draw your own kinds of block. `["week.swift"]` makes the kind `week`. See [Draw your own view](../further/views.md). |
| <a id="float-at"></a>`float-at`  | Text         | `"pointer"`       | Where your spot's float opens: `"pointer"`, or `"text-cursor"`, beside the text cursor of the front app, such as for a value to paste. Openspot falls back to the pointer when the app doesn't say where its cursor is. |
| <a id="enabled"></a>`enabled`    | Bool         | `true`            | `false` installs your spot turned off, so it runs nothing and shows nowhere until people turn on Use in its Settings. The Hub lists it, marked Off. Give it to a spot that keeps what people do, such as what they copy. |
| <a id="id"></a>`id`              | Text         | The folder's name | Openspot writes it on the first share. It stays the same when you rename the folder; see [The .spot file](spot-file.md). |
| <a id="protocol"></a>`protocol`  | Number       | `1`               | The version of the protocol the spot speaks. Openspot refuses a newer major version and asks people to update. |

#### `places`: what each place does

- `"card"` gives the spot a card. The card stays off the panel until people add it in Arrange.
- `"search"` puts the items of `show` in the panel's search; see [Answer as people type](../react/typing.md). With
  `"search"` alone, the search shows the items but not the spot.
- `"menubar"` puts the spot in the menu bar. It starts off until people turn it on.

People can take the spot out of each place in Settings. They also choose where its sheet shows: in the panel or in a
float. [Places](../../SPOTS.md#places) shows every place a spot can show in.

A spot with no `"card"` isn't in Arrange. The search then finds it by name only when it has an action with a `title`.

A spot also has no card, whatever `places` says, when all of these are true:

- It hears no event.
- It runs no `every`.
- It answers only through `search = true`, or shows each titled action only in the `⌘K` menus of other spots.

#### `views`: when Openspot builds them

- Openspot builds a view with Apple's Command Line Tools the first time it shows, and again when it changes.
- A view that fails to build shows its block's title and detail. The fault goes to `openspot check` and the spot's log.

### Names

The name of an action, a binding, an event or a setting holds no space and can't be a [reserved word](#reserved-words).
The name of a binding or an event holds no dot either. Otherwise `openspot check spots` fails. A dot in the name of an
action puts it in a submenu, so `[actions."star.week"]` shows in the submenu of `star`.

## The program

`main` names the program, and Openspot runs it in one of three ways:

- A `.js` file runs inside Openspot; see [Write it in JavaScript](../further/javascript.md).
- An address, such as `"https://example.com/spots/cities"`, sends each word to a server; see
  [A spot on a server](protocol.md#a-spot-on-a-server). It's an `https` address of any host, or `http` on `localhost`. The
  spot uses `network` without naming it. Openspot leaves out its `views`, `build`, `test`, `stay`, `files` and
  `[bindings]`, and `openspot check` names each one.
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

A share ships the built program, so a Mac with no developer tools runs it.

- The program must be a universal binary, for Apple silicon and Intel, or the share fails.
- A share also holds the source of the program and of each view. `openspot check spots` fails without it.
- A fork runs the same `build`.
- A program that only another compiler changed makes no new version. Your next share or publish sends the program you signed.
- Openspot builds each view itself.

### Tests

`test` names the command that runs your spot's tests. It's optional:

```toml
main = "ports"
build = "make"
test = "sh tests/run.sh"
```

`/bin/sh` runs it in the spot's folder, and a test fails when the command exits with an error. To run it, do:

```sh norun
openspot spot test ports
```

- Keep your tests in the `tests` folder. A share ships them and signs them with the rest, so the next author of a fork
  can run them.
- A share and `openspot spot publish` run your tests after the build, and share nothing when they fail.
- Openspot never runs them on its own, and a person who installs your spot doesn't need them.

## [uses]

`[uses]` lists the [commands](commands.md) of Openspot that your spot may call. Each key is one use, and its value says
why, in your words:

```toml
[uses]
timer = "Reminds you at the time you pick."
```

People see each use and its words when they add your spot. Openspot also shows the words when it asks people for the
macOS permission that the use needs.

Each row gives all that one use opens: the calls of `openspot` it allows, what macOS asks for, and what else changes.

| Use           | Lets your spot | Calls it opens | macOS asks for | Also |
| ------------- | -------------- | -------------- | -------------- | ---- |
| `app`         | Quit or update Openspot, and change its theme, setup, keys or menu bar. | `app quit`, `app restart`, `state backup`, `state restore`, `update check`, `update install`, `theme new`, `theme duplicate`, `theme rename`, `theme delete`, `theme open`, `theme reload`, `theme use`, `setup list`, `setup use`, `setup new`, `setup rename`, `setup delete`, `setup clean`, `setup share`, `panel open`, `panel close`, `panel reset`, `panel type`, `panel key`, `panel press`, `alias list`, `alias add`, `alias remove`, and `setting set` of `menubar`, `open`, `float`, `alias`, `key.<action>` or of the spot `openspot` | Nothing | |
| `spots`       | Add, remove, change and run other spots, and read their logs, timelines and settings. | `spot add`, `spot remove`, `spot allow`, `spot edit`, `spot prompt`, `spot share`, `spot delete`, `spot new`, `spot build`, `spot test`, `spot run`, `spot stop`, `spot log`, `spot publish`, `author add`, `author remove`, `access grant`, `store list`, `store get`, `store update`, `store revert`, `store add`, `store proposed`, `store releases`, `store approve`, `store reject`, `store remove`, `setting list`, `setting remove`, `setting get`, `set` or `change` of another spot, `action add`, `remove` or `list` of another spot, and `timeline list` of another spot or of every spot | Nothing | |
| `screen`      | Take a screenshot. | `screen sources`, `screen shot` | Screen Recording for `screen shot` | |
| `record`      | Record the screen. | `screen record start`, `screen record stop`, `screen record status` | Screen Recording; Camera, Microphone or Input Monitoring when a recording takes the camera, the microphone or the keys and clicks | |
| `windows`     | Read and move the windows of other apps. | `window frame`, `window move`, `window list` | Accessibility | Your spot may list `openspot.window.open` and `openspot.window.close` in `[on]`. |
| `color`       | Pick a colour on the screen. | `color pick` | Nothing | |
| `clipboard`   | Copy to the clipboard. | `clipboard copy` | Nothing | |
| `clipboard-read` | Read what you copied. It counts as reading your things. | `clipboard read`, `attachment add clipboard` | Nothing | |
| `paste`       | Type the clipboard into the front app. | `clipboard paste` | Accessibility | |
| `calendar`    | Read and add calendar entries. | `calendar events`, `calendar calendars`, `calendar add`, `calendar show` | Calendars; Automation for `calendar show` | |
| `reminders`   | Read, add and tick reminders. | `reminders due`, `reminders lists`, `reminders in`, `reminders add`, `reminders move`, `reminders done`, `reminders remove`, `reminders show` | Reminders | |
| `power`       | Keep the Mac awake with its lid closed, and run before the Mac sleeps. | `power lid-closed` | Keep-awake helper | Your spot may list `openspot.mac.sleep` in `[on]`, which holds the sleep for 6 seconds at most. |
| `bluetooth`   | Find Bluetooth LE devices, and read and write their values, such as a lamp's. | `bluetooth devices`, `bluetooth read`, `bluetooth write` | Bluetooth | Only a spot with it reaches Bluetooth from its own process. |
| `display`     | List the displays, and turn one off and on. | `display list`, `display off`, `display on` | Nothing | |
| `apps`        | Ask another app to quit. | `apps quit`, `app quit` with a bundle ID | Nothing | |
| `overlay`     | Show its own window, which takes clicks and keys, over the screen or as a window of an app. | None | Nothing | macOS registers only a spot with it as an app, so without it a window gets no focus. |
| `timer`       | Add, list and remove its timers. | `timer add`, `timer list`, `timer remove` | Nothing | |
| `timeline`    | Keep and read its [timeline](../remember/timeline.md). | `timeline add`, `timeline get`, `timeline list`, `timeline tag`, `timeline untag`, `timeline forget`, `timeline restore`, `timeline picture`, `timeline open`, `timeline lock`, `timeline unlock`, and `timeline pause`, `timeline resume` and `timeline delete`, which only people make | Nothing | |
| `attachment`  | Put an attachment in the panel's field; see [Put what people work on in the field](../connect/a-source.md). | `attachment add`, `attachment add clipboard` | Nothing | Your spot runs when the panel opens, to put a value in the field. It stays off the panel unless it has a sheet. |
| `context`     | Read the front tab, the files selected in Finder, and the selected text. | `front app`, `browser tab`, `browser tabs`, `browser page`, `selection read`, `access list`, `access ask` | Automation for the browser calls; Accessibility or Automation for `selection read`, for the selected text or Finder | A read from `show` never asks macOS. It fails while Openspot doesn't have the permission yet. |
| `browser`     | Open a page, and close a browser's front tab. | `browser open`, `browser close` | Automation of the browser | |
| `network`     | Reach the network, any site, or only the sites of [`[uses.network]`](#usesnetwork). | `link read`, `account authorize`, `spot browse`, `server add`, `server remove` | Nothing | A fetch reads 32 MB at most. |
| `full-access` | Run outside the sandbox. | None | Each permission people gave Openspot | The Store warns people before they install such a spot. |

A program of the Mac, such as `open <url>`, needs no use, and [The sandbox](sandbox.md) says what `network`
and `files` open. A spot needs a permission when a call of one of its own uses needs it. When a call only may need a
permission, Openspot asks for it at the first use, and it never stops the spot.

### account

No call prints or takes the 12 words. Only Openspot's own spots can make, sign out or sync the account:
`account new`, `account sign-out` and `account sync` answer only a spot of
`core/openspot.spot` that names `account` in its uses. Openspot removes `account` from the uses of any other spot, and
`openspot check spots` reports it. The calls of such a spot stay out of the call log and the playground. `state forget`
answers you in Terminal and such a spot, and refuses any other spot.

### A call with no use

A call whose use `spot.toml` doesn't name fails. Openspot tells people once a day for each spot and use. Until they
allow it, the spot shows Needs permission in Settings; see
[A use the spot didn't name](sandbox.md#a-use-the-spot-didnt-name).

`openspot check spots` finds such a call when a `.sh` or `.js` file writes it out. `openspot spot stats` lists each one
that a run made.

`openspot check spots` fails on a use it doesn't know, and the app refuses a spot that lists one.

### Who may call

Only your own processes can reach the API. Openspot knows which spot makes each call by [the link](protocol.md#the-link),
not by the variables of the process.

A button of a [peek](../show/peek.md) runs its `action=` as one `openspot` command, with the uses of the spot whose
sheet shows it. It starts no shell. When the Timeline keeps a peek, it still shows its spot's words after that spot is
gone, but it drops each button that would run the spot.

A secret setting is read only by its own spot, with `setting get`, and changed only from its row in Settings:

- For another spot or Terminal, `setting get` prints `•••`, `setting list` prints `set`, and `setting set` fails.
- Its row in Settings shows it to you after Touch ID or your password, which holds for 5 minutes.
- Openspot keeps the secret in the Keychain, under the spot's id and the setting's key, never in the config.
- It removes the secret with the spot.

## [uses.spots] and [uses.app]

`spots = "why"` lets your spot reach every other spot, and `app = "why"` every call of `app`. A table in its place
names each one, with why, and the review shows each:

```toml
[uses.spots]
"clipboard" = "Opens your clipboard."

[uses.app]
"theme use" = "Switches to the theme you pick."
```

- `[uses.spots]` lists the ids of the spots your spot may run, read and change. A call that names another spot, such as
  `setting get --spot <id>`, fails. `timeline list --all` fails too, since it reads every spot.
- A spot with both `spots` and `timeline` can read the timelines of other spots, so its level counts it as reading.
- `[uses.app]` lists the calls your spot makes, such as `"panel press"`. Any other call of `app` fails.
- `app` with a reason alone, or a table that lists `state backup`, `state restore` or `update install`, makes your spot
  Full Access, since these reach every spot's data or the app itself. See [What each level means](../../TRUST.md#what-each-level-means).

## [uses.browser]

`browser = "why"` in `[uses]` lets your spot open any page. `[uses.browser]` in its place names each site whose pages it opens, with why:

```toml
[uses.browser]
"github.com" = "Opens your repo."
```

- [`openspot browser open`](commands-work.md#browser-open) then opens only an `http` or `https` page of these sites, and the sandbox keeps
  your spot's program from opening a link itself, unless your spot may reach any site.
- The review lists each site under Sends, since a page's address can hold what your spot read.

## [uses.network]

`network = "why"` in `[uses]` lets your spot reach any site. `[uses.network]` in its place names each site it reaches,
with why:

```toml
[uses.network]
"api.example.com" = "Reads the price of your coins."
"usage.example.com" = { why = "Reads your team's usage.", authorize = true }
```

- Each key is a host, with its port when it has one, such as `"localhost:8792"`.
- Your spot then reaches only these sites. Its program reaches them through Openspot, which sets [the proxy
  variables](protocol.md#the-link), so `curl` and most tools work as they are. A tool that ignores them reaches nothing.
  `env.fetch`, `openspot link read` and every other call refuse any other site. `env.fetch` follows a redirect only to
  these sites, and otherwise gives you the answer that redirects, such as a `302`.
- It shows a [picture](blocks.md#pictures) from the web only from these sites, redirects too.
- People see "Sends to api.example.com" and your words when they add your spot. An update that adds a site asks again.

`authorize = true` lets your spot sign to that site as the person:

- `env.fetch(url, { authorize: true })` to an `https` address of that host carries an `Authorization: Nostr …` header. It's a [NIP-98](https://github.com/nostr-protocol/nips/blob/master/98.md) event that the person's account signs.
- A [remote spot](../further/server.md#sign-each-word-as-you) whose server is that host signs each word the same way.
- `openspot spot browse` and `openspot spot add` sign their reads of a server of that host; see [spot browse](commands-spots.md#spot-browse).
- An update of a remote spot signs only when the spot itself gives its server `authorize = true`. A restore of one reads it as anyone.
- Openspot signs only to `https`. A Debug build also signs to `http://localhost`.
- A Debug build sends each fetch to `api.openspot.sh` to its own local server, and signs it as to `api.openspot.sh`.
- A fetch without `authorize: true` is never signed.
- A shell spot gets the same header from [`openspot account authorize`](commands-panel.md#account-authorize), such as for `curl`.
- People see "Authorizes as you to usage.example.com" and your words when they add your spot. An update that adds a host asks again.

The server checks the header and decides what the key may do.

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
| `pipe`       | A stream of bytes; see [inputs.\<name\>](#inputsname). |

A type in brackets is a list, such as `[file]` or `[choice]`. Each value is one line, with the key repeated. `pipe`
has no list.

An input `page` of type `attachment` comes as `input.page.url=`, `input.page.text=`, or `input.page.file=` once for each
file. A [timer](commands-keep.md#timer-add) of the action takes the same, such as `page.url=https://example.com`.

Only a setting takes `[item]`: a list whose rows your spot gives, as the items that the action of the setting's name
prints. See [Keep a list in Settings](../remember/a-list-in-settings.md).

Only a setting takes `[channel]`: the addresses of the channels that people pick. Your spot can't set it. It
counts as reading, so the [level](../../TRUST.md#what-each-level-means) of a spot that also sends to a site is Shares Your
Data. See [Take text from anywhere](../connect/channels.md).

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
| `type`        | Required. One of the [types](#types), but not `attachment` or `pipe`. |
| `title`       | The words of its row. Default: its name, capitalised.       |
| `description` | What it's for.                                              |
| `icon`        | The icon of its row.                                        |
| `default`     | Its value until people choose one. Not for a list.          |
| `options`     | The values of a `choice`. A `choice` needs one at least.    |
| `takes`       | The kinds of file that a `file` or `[file]` setting takes, in the words of [`takes`](#takes) of an action. `["app"]` picks apps, starting in Applications. |

A setting with neither a value nor a `default` sends no line.

#### The row of each type

- A `choice` draws a menu of its `options`, and a `bool` a switch.
- A `[file]` draws a list of folders, with a remove button on each and Add Folder….
- A `[channel]` draws a list of the channels people picked, and an `[item]` the rows your spot gives.
- Any other list, such as `[url]`, draws a text field that adds a value and a button that removes the selected one.
- Any other type draws a text field. Return keeps the value, and an empty field removes it.

#### `[item]`: the rows your spot gives

An `[item]` setting is a section of your spot's Settings, titled by its `title`, with a row for each item that the
action of its name prints, such as `[actions.senders]` for `senders`. Openspot keeps no value of it, and sends no line.

- Its `description` shows above the rows.
- A row shows the item's `icon`, `title` and `detail`, and the switch of a `field` with `type=bool` whose `parent` is the
  item.
- `new=<action>` on the `role=list` box adds a + button under the rows, which runs that action. It may show a
  [form](../act/forms.md) in Settings. A form of only text fields stacks each title above its field, and a `readonly`
  field shows its value as code that people can select.
- A `button` of that action with `scope=spot` gives + its `title`. An action with a `title` in `spot.toml` is also a
  command of the search, with a shortcut under Open It.
- A `button` with `shortcut=cmd+backspace` and `scope=item` adds a − button. It, or `⌘⌫`, runs that action with the
  selected row, after a toast of its `confirm` that you can undo.
- With neither, the rows show with no table.
- Openspot runs the action again when the page opens, after each of these runs, and when your spot
  [keeps a cache value](commands-keep.md#cache-set) that changed.

`float` names the key of your spot's float, which people change in its Settings. It takes only a `default`, such as `float = { default = "option+cmd+v" }`, which Openspot gives the float when people turn your spot on, unless another key already uses it.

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

| Key                                       | Type                        | Default         | What it does                                              |
| ----------------------------------------- | --------------------------- | --------------- | --------------------------------------------------------- |
| `title`                                   | Text                        | None            | The words people run the action by. An action with no title runs only from a button, a view, a timer or another spot. |
| `detail`                                  | Text                        | None            | A line under the title, in the `⌘K` menu, the search and `openspot spot actions`. |
| `icon`                                    | Text                        | The spot's icon |                                                           |
| <a id="inputsname"></a>`inputs.<name>`    | A type or an [input](#an-input) table | None  | A value the action takes. [Ask for details in a form](../act/forms.md) shows how people fill it in. |
| <a id="outputsname"></a>`outputs.<name>`  | A type or an [input](#an-input) table | None  | A value the action gives back, as a key of its [`out=` answer](protocol.md#the-answer). |
| `close`                                   | Bool                        | `true`          | `false` keeps the panel open after the action runs.       |
| <a id="confirm"></a>`confirm`             | Text                        | None            | The words of a toast that waits before the action runs, written as what will happen. |
| `destructive`                             | Bool                        | `false`         | `true` shows the action in red in the `⌘K` menu, for an action that deletes or removes, such as Uninstall…. |
| <a id="dry-run"></a>`dry-run`             | Bool                        | `false`         | `true` lets an agent run the action as a read first, to see what it would do. |
| <a id="takes"></a>`takes`                 | List of text                | None            | The kinds of value that the action's input takes: `image`, `video`, `audio`, `text`, `link`, `color`, `file`, `folder`, `spot`, a file ending such as `png`, or `*` for any file. See [How it takes it](../connect/attachments.md#how-it-takes-it). |
| <a id="offers"></a>`offers`               | List of text                | None            | `["attachments"]` shows the action only for an attachment. See [Offer an action](../connect/attachments.md#offer-an-action). `["actions"]` shows it in the `⌘K` menu of other spots' cards. See [An action on other cards](#an-action-on-other-cards). |
| <a id="value"></a>`value`                 | Text                        | None            | What each press hands your spot as `input.openspot.value`, such as a size. See [Actions people change](#actions-people-change). |
| <a id="changes"></a>`changes`             | Bool                        | `false`         | `true` lets this action change each action that has a `value`, or that your spot [adds](commands-keep.md#action-add), and add new ones. See [Actions people change](#actions-people-change). |
| <a id="timeout"></a>`timeout`             | Text                        | None            | How long a call may wait for its answer, up to `24h`, such as `"10m"`. |
| `uses`                                    | Table                       | None            | The [uses](#uses) that only this action needs, such as `{ paste = "Types the date." }`. The spot opens without them, and only this action waits for people to allow them. |

#### `pipe` inputs and outputs

A `pipe` input holds the bytes that the caller of [`openspot run`](commands-spots.md#run) pipes in, or the bytes of
[an attachment](../connect/attachments.md#take-the-bytes) or a drop. Your program reads
it with [`openspot pipe in`](commands-spots.md#pipe-in), since its own stdin carries the protocol.

A `pipe` output holds the bytes that your program sends with [`openspot pipe out`](commands-spots.md#pipe-out), and that
`openspot run` prints in place of the `out=` block. Run on an attachment or a drop, it replaces the clipboard when the
action ends well: a picture as a picture, other bytes as text.

- A copied picture comes as its bytes, and Openspot writes no file for it.
- A file comes as its bytes. The input takes one file, not a folder.
- A link or a text comes as its UTF-8.

An action has one `pipe` input and one `pipe` output at most, and `openspot check spots` fails on a second. Only an
input or an output of an action takes `pipe`.

#### `confirm`: the wait and its undo

A press shows a toast of its words, such as `Deleting the link.`, and a ring that empties over the Time to undo people
set, 5 seconds by default. Then the action runs. To undo the press, people click the toast or press `⌥⌘O`.
When a list's action takes `cmd+backspace`, its row leaves the list at the press, and undo brings it back.

A run by `openspot spot run` or by another spot doesn't wait. A quit during the wait drops the run.

#### `dry-run`: how an agent asks first

An agent asks for a dry run with `--dry-run`. The run is a read and gets `input.openspot.dry-run=true`, so it prints
what it would do and changes nothing. A press of a person always runs the action itself. To show people what it would
do, give it a page of its own, as [Show what it would do first](../act/actions.md#show-what-it-would-do-first) does:

```sh
openspot spot run cleanup purge --dry-run
```

An act that can be undone, such as a move to the Trash, takes no dry-run: it just happens and names what it moved;
see [Show what it would do first](../act/actions.md#show-what-it-would-do-first).

#### `timeout`: an answer that comes later

A call of an action with `timeout` may take that long to answer. Use it for an answer that a later act gives, such as a
press on your card:

```toml
[actions.add]
timeout = "24h"
```

- The call's run has `timeout` as its limit, in place of 60 seconds.
- In JavaScript, the action returns a promise, and a later call settles it; see [Limits](javascript-api.md#limits).
- The caller keeps waiting, such as `openspot spot run` in a terminal.
- Your card doesn't show the wait as work, unless the call prints a `title` or a `detail` to say what it does.
- A call that outlives `timeout` ends with exit code 5, as an alert that no one answered does.

#### `offers`: the order of actions under an attachment

The actions under an attachment come in this order:

1. Openspot's own actions for the value's type, in the order people keep; see
   [Put an action first](../use/hand-to-a-spot.md#put-an-action-first).
2. The actions whose `pattern` matches.
3. The rest.

### Actions people change

- In your spot's Settings, people rename or remove each action that has a `value` and each action your spot adds.
- A click on the icon of one runs the action with `changes = true`, with the clicked action's id as `input.openspot.item=` and its
  value as `input.openspot.value=`. The `changes` action's own row runs it with neither.
- People can give one shortcut to several actions of your spot that have a `value`. They take turns: a press runs the
  program once, with the id of the first one and each value as its own `input.openspot.value=` line, in the order of
  Settings. Your program picks the next value.
- An action with `confirm` never takes turns.

[Let people add actions](../act/add-actions.md) builds one.

### A sheet on an attachment

When an attachment or a drop runs an action, Openspot closes the panel first, so a paste or a key goes to the app in
front. With `close = false`, Return opens your sheet on the value instead:

- Until the sheet closes, each of its calls gets the value as the action would, and the attachment's app as
  `input.openspot.app=`.
- The sheet shows Loading… until `show` answers.
- A [form](../act/forms.md) that `show` prints replaces the list. Return calls its action with its values and the
  attachment's value, and Save shows its `wait` until the action answers. Esc closes the sheet.
- With a [`pipe` input](#inputsname), each call of the sheet gets only the value's title. The first call of the action
  that the form makes gets the bytes.
- With every value at hand, your spot calls the action itself.

When several actions take a drop, the `⌘K` menu opens with only those and the files as an attachment, and Return runs the
first.

### An action on other cards

An action with `offers = ["actions"]` shows in the `⌘K` menu of other spots' cards, under your spot's name. A press
calls it with the card's spot id as `input.openspot.item=`. The menu lists your first three actions while it has room,
and typing finds the rest.

Words after `actions`, with commas between them, choose the cards, such as `["actions mine, on-panel"]`:

| Word                      | The action shows                                            |
| ------------------------- | ----------------------------------------------------------- |
| `mine`, `core`, `builtin` | On people's own spots, the ones that come with Openspot, or the app's own. |
| `on-panel`, `off-panel`   | Only on a spot that is on the panel, or off it.             |
| `running`                 | Only while the spot has a program running in the background. |
| `search`                  | Only when people type in the menu.                          |

People can take your spot's actions out of these menus and out of the ones of an attachment with its
[Context Menu switch](../use/the-panel.md#choose-where-a-spot-shows), or with
`openspot setting set --spot <id> menu false`.

### A spot with no sheet

A spot with no sheet runs its first titled action when people press its card, and its `⌘K` menu lists the others. A
spot whose only answers are titled actions or `search` gets a sheet only when `[on]` names an event or `every`, or `places` holds `"search"`.

### Return on a sheet

When a spot has a sheet and one action, Return runs that action only when it closes the panel.

## An input

An input, an output, or a value of an event takes a type alone, such as `url = "url"`, or a table with these keys:

| Key           | Is                                                            |
| ------------- | ------------------------------------------------------------- |
| `type`        | Required. One of the [types](#types).                         |
| `required`    | `true` when each call must give it. Default: `false`.         |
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

`spot` is the other spot's [`id`](#id), such as `reminders`, or `openspot/timeline` for a spot of the app. Your spot then
runs `picker.<action>` and hears `picker.<event>`. It reaches no spot it doesn't bind. See
[Talk to other spots](../connect/other-spots.md).

A spot bound as `history` opens on `⌘Y` in place of the Timeline, such as
`history = { spot = "reminders" }`.

## [events.\<name\>]

Each table is one event your spot sends with `openspot emit`:

```toml
[events.streak]
days = "number"
```

Each key is one value of the event, with a type or an [input](#an-input) table.

## [on]

`[on]` says when Openspot runs your spot on its own. Each key is off until you set it:

```toml
[on]
every = 60
"openspot.power.change" = true
```

Each key runs the word of the same name, or `show` where [When each word comes](protocol.md#when-each-word-comes) says
so.

| Key                            | Runs                                                       |
| ------------------------------ | ---------------------------------------------------------- |
| `every = 60`                   | Again and again while the spot shows, each so many seconds. |
| `schedule = ["0 9 * * 1-5"]`   | At each cron line, shown or not.                           |
| `command = ["hex"]`            | When people type `/hex` in the panel's search.             |
| `search = true`                | As people type in the panel's search; see [Answer as people type](../react/typing.md). |
| `"openspot.<event>" = true`    | When Openspot sends the event.                             |
| `"<binding>.<event>" = true`   | When a spot you bind sends the event.                      |
| `skip-while-hidden = ["openspot.power.change"]` | Each event it names, only while the spot shows; see [When an event reaches your spot](protocol.md#when-an-event-reaches-your-spot). |

Each word of `command` starts with a letter, and holds only letters, digits, `-` and `_`. The run gets it as
`input.openspot.name`, as written here, also after people rename the command. A run that prints nothing closes the
panel as it ends.

Some events take a value in place of `true`:

- A regex, such as `"openspot.power.change" = "^battery$"`, runs only when the event's value matches. These events take
  one: `openspot.panel.open`, `openspot.app.front`, `openspot.app.update`, `openspot.access.change`,
  `openspot.store.verdict`, `openspot.store.update`, `openspot.power.change`, `openspot.disk.mount`,
  `openspot.device.connect`, `openspot.window.open`, `openspot.window.close`, `openspot.channel.message`,
  `openspot.display.sleep` and `openspot.display.wake`. In a spot with the use `attachment`, `openspot.panel.open` takes
  only `true`.
- `"openspot.attachment.pick"` takes a regex of the front app's bundle ID, or `"browsers"`; see
  [Give a value](../connect/a-source.md#give-a-value).
- `"openspot.cache.<name>"` takes an age, a number with `s`, `m`, `h` or `d`, such as `"1d"`; see [Keep a copy that goes old](../remember/cache.md).
- `"openspot.calendar.change"` and `"openspot.reminders.change"` take `{ days = 30 }`, how many days ahead your spot
  reads, where day 1 is today. `true` means 14 days. Openspot watches the most days that any spot names.

## [authors]

`[authors]` names the accounts that may publish the next version of your spot, beside you:

```toml
[authors]
alice = "5e297f06b331235ea62f9854d099835e0725e09a0e12fae0c9135b7ea62ccd51"
```

- Each value is an account ID. A handle can move to another account, and an account ID can't. The key is only a name for
  people who read the file.
- [`openspot author add`](commands-spots.md#author-add) finds the ID of a handle and writes the line.
- An Openspot too old to know authors keeps the version it has when an author publishes.
- The list counts once you sign a release with it. [Who owns the spot](spot-file.md#who-owns-the-spot) says what an author
  can do.

## Words Openspot calls

Openspot sends these events. [The words](protocol.md#the-words) says when each word comes, its mode and its inputs.

| Word                        |
| --------------------------- |
| `openspot.panel.open`       |
| `openspot.sheet.open`       |
| `openspot.spot.want`        |
| `openspot.sheet.text`       |
| `openspot.sheet.more`       |
| `openspot.attachment.pick`  |
| `openspot.setting.change`   |
| `openspot.clipboard.change` |
| `openspot.app.front`        |
| `openspot.app.update`       |
| `openspot.app.launch`       |
| `openspot.access.change`    |
| `openspot.spot.install`     |
| `openspot.store.verdict`    |
| `openspot.store.update`     |
| `openspot.store.proposal`   |
| `openspot.screen.wake`      |
| `openspot.system.load`      |
| `openspot.power.change`     |
| `openspot.disk.mount`       |
| `openspot.device.connect`   |
| `openspot.calendar.change`  |
| `openspot.reminders.change` |
| `openspot.window.open`      |
| `openspot.window.close`     |
| `openspot.channel.message`  |
| `openspot.channel.remove`   |
| `openspot.mac.sleep`        |
| `openspot.mac.wake`         |
| `openspot.display.sleep`    |
| `openspot.display.wake`     |

## Reserved words

Your spot's actions, bindings, events and settings can't take these words, or `openspot check spots` fails:

- **Words without a dot:** `show`, `press`, `search`, `every`, `schedule`, `drag` and `command`. They're the only
  words of Openspot without one.
- **The prefix `openspot`:** each other word Openspot calls starts with `openspot.`, and a later version adds words only
  there.
- **Keys of the input:** `openspot`, which holds each input Openspot adds, and `data`, which holds your keys on an item.
- **Names of settings:** `icon`, `menubar`, `attachment`, `menu`, `open`, `float`, `search`, `search-items`, `panel`,
  `panel-shortcut`, `tray`, `enabled`, `alias`, `files`, any `key.<action>`, and each of Openspot's own settings but
  `theme`, such as `slow`.
- **Names of bindings:** `clock` and `timer`. Openspot takes an event of such a binding in `[on]` for an unknown key.

## The app's own keys

A few keys work only in Openspot's own spots: `edits`, `starts` and `[scripts.<name>]`, and `shortcut` and
`when` in an action. See
[The app's own words](../../core/AGENTS.md#the-apps-own-words).
