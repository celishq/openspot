# spot.toml

`spot.toml` describes your spot: its program, its name, what it may use, and what it offers.
[Your first spot](../first-spot.md) writes one.

A spot that uses most parts of the file looks like this:

```toml
main = "water.sh"
title = "Water"
icon = "drop"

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

| Part                             | Holds                                 |
| -------------------------------- | ------------------------------------- |
| [Keys](#keys)                    | The program, the name and the look.   |
| [`[uses]`](#uses)                | The commands of Openspot it may call. |
| [`[settings]`](#settings)        | The choices people make for it.       |
| [`[actions.<id>]`](#actionsid)   | What it does when people ask.         |
| [`[bindings]`](#bindings)        | The other spots it calls or hears.    |
| [`[events.<name>]`](#eventsname) | The events it sends.                  |
| [`[on]`](#on)                    | When it runs on its own.              |
| [`[authors]`](#authors)          | Who else may publish it.              |

- Openspot skips a key it doesn't know; see [Versions](protocol.md#versions). Openspot's own spots take
  [a few more](../../core/AGENTS.md#the-apps-own-words).
- [`openspot schema`](commands-build.md#schema) prints a JSON Schema for your editor.

## The folder

A spot is a folder in `~/.config/openspot/spots`, such as `ports.spot`. Its id is its [`id`](#id) key, or else the
folder's name without `.spot`. It holds 64 MB at most, and a share of it 25 MB.

| File                             | Is                                                                                  |
| -------------------------------- | ----------------------------------------------------------------------------------- |
| `spot.toml`                      | This file, 64 KB at most.                                                           |
| The program                      | The file that `main` names.                                                         |
| <a id="readmemd"></a>`readme.md` | The Markdown page people read in the Store and before they add the spot, beside its [`detail`](#detail) and samples. It takes headings, **bold**, _italics_, `code`, links, lists, quotes, code blocks, tables, rules, and images and videos from the folder or the web. A first heading that repeats the spot's name is left out. People can select the words, and Copy takes the whole readme as you wrote it. [Write its page](../further/share.md#write-its-page) shows one. |
| <a id="samples"></a>`samples/`   | 2 to 4 frames with made-up data, which the Store draws without running your code, such as `samples/1-sunny-morning.frame`. The number orders them, the words are the caption, and the first is the card. A `value` or an `icon` can name an image of your spot's folder, such as `value=looks/Sticker.jpg`. See [Show it in the Store](../further/share.md#show-it-in-the-store). |
| `tests/`                         | Your [tests](#tests).                                                               |

A [share](../further/share.md) sends every file except hidden ones.

## Keys

These keys go at the top of the file, before the first table. Only `main` is required.

| Key                              | Type         | Default           | What it does                                                                     |
| -------------------------------- | ------------ | ----------------- | -------------------------------------------------------------------------------- |
| <a id="main"></a>`main`          | Text         | Required          | The program that runs, such as `"ports.sh"`, or the address of a server that runs it. See [The program](#the-program). |
| <a id="title"></a>`title`        | Text         | The folder's name | The spot's name, on its card and in the search.                                  |
| <a id="icon"></a>`icon`          | Text         | None              | An SF Symbol, an emoji, a [logo](logos.md), an image file of the folder, or a colour as `#rrggbb`. Openspot draws it as a square. |
| <a id="detail"></a>`detail`      | Text         | None              | The line under the title.                                                        |
| <a id="size"></a>`size`          | Text or list | `"wide"`          | The card's first size: `"small"` is one cell, `"wide"` two side by side, `"square"` two by two, `"strip"` four in a row and `"large"` four by two. People change it in Arrange. A list, such as `["strip", "large"]`, gives the only sizes that Arrange offers, the first size first. [`rows`](blocks.md#the-head) sets the card's height. |
| <a id="keywords"></a>`keywords`  | List of text | None              | More words that find the spot in the panel's search.                             |
| <a id="places"></a>`places`      | List of text | `["card"]`        | The [places](#where-a-spot-shows) people can turn on: `"card"`, `"search"`, `"menubar"` and `"attachment"`. |
| <a id="stay"></a>`stay`          | Bool         | `false`           | `true` [keeps the program running](../further/staying.md), and it gets each word on stdin. Not for a `.js` spot or one with `files`. |
| <a id="files"></a>`files`        | List of text | None              | The only folders of a person that the spot [reads and writes](sandbox.md#what-a-spot-can-reach), each starting with `/` or `~`. `["~"]` is the whole home folder. Your spot gets each one as a `setting.files=` line. See [Reach only some folders](../connect/the-mac.md#reach-only-some-folders). |
| <a id="build"></a>`build`        | Text         | None              | The command line that makes `main`, such as `"make"`. See [A program you build](#a-program-you-build). |
| <a id="test"></a>`test`          | Text         | None              | The command line that runs your spot's [tests](#tests).                          |
| <a id="views"></a>`views`        | List of text | None              | The SwiftUI files that draw your own kinds of block: `["week.swift"]` makes the kind `week`. See [Draw your own view](../further/views.md). |
| <a id="sheet"></a>`sheet`        | Bool         | `true`            | `false` says your spot has [no sheet](#a-spot-with-no-sheet), so it has no float and no Open in its `⌘K` menu. |
| <a id="float-at"></a>`float-at`  | Text         | `"pointer"`       | Where your spot's float opens: `"pointer"`, or `"text-cursor"`, beside the text cursor of the front app, or at the pointer when the app doesn't say where its cursor is. |
| <a id="float-size"></a>`float-size` | Text      | The size of the sheet | The width and height in points that a float of your spot starts with, such as `"640x480"`, when its sheet holds a `multiline` field or a table. A frame's [`width`](blocks.md#the-head) wins over it. People resize it, and it keeps their size. |
| <a id="enabled"></a>`enabled`    | Bool         | `true`            | `false` installs your spot turned off, so it runs nothing and shows only in the Hub, marked Off, until people turn on Use in its Settings. Give it to a spot that keeps what people do, such as what they copy. |
| <a id="menubar"></a>`menubar`    | Bool         | `false`           | `true` starts your spot in the menu bar, where it shows only while its frame has a [`menubar:flex`](classes.md#prefixes) block, such as while a timer runs. Needs `"menubar"` in `places`. People can turn it off in Settings. |
| <a id="macos"></a>`macos`        | Text         | `"15"`, or `"26"` with `build` or `views` | The oldest macOS your spot runs on, such as `"26"` or `"15.4"`. See [The macOS a spot needs](#the-macos-a-spot-needs). |
| <a id="id"></a>`id`              | Text         | The folder's name | Openspot writes it on the first share, and it stays when you rename the folder. See [The .spot file](spot-file.md). |
| <a id="protocol"></a>`protocol`  | Number       | `1`               | The [version of the protocol](protocol.md#versions) the spot speaks.             |

### Where a spot shows

- `"card"` gives the spot a card. The card stays off the panel until people add it in Arrange. A spot without `"card"`
  isn't in Arrange, and the search finds it by name only when it has an action with a `title`.
- `"search"` puts the items of `show` in the panel's search; see [Answer as people type](../react/typing.md). With
  `"search"` alone, the search shows the items but not the spot.
- `"menubar"` puts the spot in the menu bar, off until people turn it on, unless the spot has [`menubar = true`](#menubar).
- `"attachment"` lets the spot [put what people work on in the field](../connect/a-source.md). With `"attachment"` alone, it
  has no card. Your spot runs when the panel opens, to put a value there.

People can also put the card of any spot that has one on their desktop. No key of `spot.toml` does that.

People can take the spot out of each place in Settings, and choose whether its sheet shows in the panel or in a float.
[Places](../../SPOTS.md#places) shows every place.

Whatever `places` says, a spot has no card when it hears no event, runs no `every`, and answers only through
`search = true` or with titled actions that show only in the `⌘K` menus of other spots.

## The program

`main` names the program, and Openspot runs it in one of three ways:

| `main`                       | Runs                                                                                        |
| ---------------------------- | ------------------------------------------------------------------------------------------- |
| A `.js` file                 | Inside Openspot; see [Write it in JavaScript](../further/javascript.md).                    |
| An address, such as `"https://example.com/spots/cities"` | On [a server](protocol.md#a-spot-on-a-server): `https` on any host, or `http` on `localhost`. The spot uses `network` without naming it. Openspot leaves out its `views`, `build`, `test`, `stay`, `files` and `[bindings]`, and `openspot check` names each one. |
| Any other program            | As the Mac runs it: a script with `#!`, or a binary.                                        |

### A program you build

Openspot compiles no language, so a compiled spot names the command that makes its program in `build`:

```toml
main = "ports"
build = "make"
```

- `/bin/sh` runs the command in the spot's folder.
- `openspot spot build` and `openspot check spots` run it when a file of the folder is newer than the program. A load
  never does, so build after each change.
- The program must be a universal binary, for Apple silicon and Intel, or the share fails.
- A share ships the built program with its source and the source of each view, so it runs on a Mac with no developer
  tools. `openspot check spots` fails without the source.
- A fork runs the same `build`.
- A program that only another compiler changed makes no new version. Your next share sends the program you signed.

Openspot builds each view itself, with Apple's Command Line Tools, when it first shows and when it changes. A view that
fails to build shows its block's title and detail, and the fault goes to `openspot check` and the spot's log.

### The macOS a spot needs

`macos` names the oldest macOS your spot runs on. On an older Mac, the Store shows "Needs macOS 26" in place of Get, and
Openspot neither adds nor runs the spot.

```toml
main = "ports"
build = "make"
macos = "15"
```

- With no `macos`, a spot with `build` or `views` needs macOS 26, and any other spot needs macOS 15.
- Openspot builds each view for this version, so a call to a newer macOS fails to build. To use one and still run on the
  older version, put it in `if #available(macOS 26, *)`.
- `openspot check spots` and a share fail when the program in `main` needs a newer macOS than this. The `-target` of its
  build sets what it needs.
- Openspot can't tell which macOS a script needs, so name it when your script runs a tool that an older one lacks.

### Tests

`test` names the command that runs your spot's tests, such as `test = "sh tests/run.sh"`. To run them, do:

```sh norun
openspot spot test ports
```

- `/bin/sh` runs the command in the spot's folder, and the tests fail when it exits with an error.
- Keep them in the `tests` folder. A share signs and ships them, so the author of a fork can run them.
- A share and `openspot spot publish` run them after the build, and share nothing when they fail. Openspot runs them at no
  other time.

## [uses]

`[uses]` lists the [commands](commands.md) of Openspot that your spot may call. Each key is one use, and its value says
why, in your words. A call that reads nothing of people's and changes only what is your spot's, such as a timer, or that
copies to the clipboard, needs no use:

```toml
[uses]
calendar = "Shows your next event."
```

People see each use and its words when they add your spot, and again when Openspot asks for the macOS permission that the
use needs. This table gives all that each use opens:

| Use           | Lets your spot | Calls it opens | macOS asks for | Also |
| ------------- | -------------- | -------------- | -------------- | ---- |
| `app`         | Quit or update Openspot, and change its theme, setup, keys or menu bar. | `app quit`, `app restart`, `state backup`, `state restore`, `update check`, `update install`, `theme new`, `theme duplicate`, `theme rename`, `theme delete`, `theme open`, `theme reload`, `theme use`, `setup list`, `setup use`, `setup new`, `setup rename`, `setup delete`, `setup clean`, `setup share`, `panel open`, `panel close`, `panel reset`, `panel type`, `panel key`, `panel press`, `alias list`, `alias add`, `alias remove`, `desktop on`, `desktop off`, and `setting set` of `menubar`, `open`, `float`, `alias`, `key.<action>` or of the spot `openspot` | Nothing | |
| `spots`       | Add, remove, change and run other spots, and read their logs, timelines and settings. | `spot add`, `spot remove`, `spot allow`, `spot edit`, `spot prompt`, `spot share`, `spot delete`, `spot new`, `spot build`, `spot test`, `spot run`, `spot stop`, `spot log`, `spot publish`, `author add`, `author remove`, `access grant`, `store list`, `store get`, `store update`, `store revert`, `store add`, `store proposed`, `store releases`, `store approve`, `store reject`, `store remove`, `setting list`, `setting remove`, `setting get`, `set` or `change` of another spot, `action add`, `remove` or `list` of another spot, and `timeline list` of another spot or of every spot | Nothing | |
| `screen`      | Take a screenshot. | `screen sources`, `screen shot` | Screen Recording for `screen shot` | |
| `record`      | Record the screen, and all that `screen` opens. | `screen record start`, `screen record stop`, `screen record status` | Screen Recording; Camera, Microphone or Input Monitoring when a recording takes the camera, the microphone or the keys and clicks | |
| `windows`     | Read and move the windows of other apps. | `window frame`, `window move`, `window list` | Accessibility | Your spot may list `openspot.window.open` and `openspot.window.close` in `[on]`. |
| `clipboard-read` | Read what you copied. It counts as reading your things, unless only [an action](#actionsid) names it. | `clipboard read`, `attachment add clipboard` | Nothing | |
| `paste`       | Type the clipboard into the front app. | `clipboard paste` | Accessibility | |
| `calendar`    | Read and add calendar entries. | `calendar events`, `calendar calendars`, `calendar add`, `calendar show` | Calendars; Automation for `calendar show` | |
| `reminders`   | Read, add and tick reminders. | `reminders due`, `reminders lists`, `reminders in`, `reminders add`, `reminders move`, `reminders done`, `reminders remove`, `reminders show` | Reminders | |
| `power`       | Keep the Mac awake with its lid closed, and run before the Mac sleeps. | `power lid-closed` | Keep-awake helper | Your spot may list `openspot.mac.sleep` in `[on]`, which holds the sleep for 6 seconds at most. |
| `bluetooth`   | Find Bluetooth LE devices, and read and write their values, such as a lamp's. | `bluetooth devices`, `bluetooth read`, `bluetooth write` | Bluetooth | Only a spot with it reaches Bluetooth from its own process. |
| `display`     | List the displays, and turn one off and on. | `display list`, `display off`, `display on` | Nothing | |
| `apps`        | Ask another app to quit, and close a browser's front tab. | `apps quit`, `app quit` with a bundle ID, `browser close` | Automation of the browser for `browser close` | |
| `overlay`     | Show its own window, which takes clicks and keys, over the screen or as a window of an app. | None | Nothing | macOS registers only a spot with it as an app, so without it a window gets no focus. |
| `context`     | Read the front tab, the files selected in Finder, and the selected text. | `front app`, `browser tab`, `browser tabs`, `browser page`, `selection read`, `access list`, `access ask` | Automation for the browser calls; Accessibility or Automation for `selection read`, for the selected text or Finder | A read from `show` never asks macOS. It fails while Openspot doesn't have the permission yet. |
| `open`        | Open links in a browser or another app. Only a spot that reads people's things needs it. | `browser open`, and `open` with a link | Nothing | |
| `network`     | Reach the network, any site, or only the sites of [`[uses.network]`](#usesnetwork). | `link read`, `account authorize`, `spot browse`, `server add`, `server remove` | Nothing | A fetch reads 32 MB at most. |
| `full-access` | Run outside the sandbox. | None | Each permission people gave Openspot | The Store warns people before they install such a spot. |

- A program of the Mac needs no use, and [The sandbox](sandbox.md) says what it can reach.
- A spot needs a permission when a call of one of its uses needs it. When a call only may need one, Openspot asks at the
  first use, and it never stops the spot.
- A call whose use `spot.toml` doesn't name [fails](sandbox.md#a-use-the-spot-didnt-name). `openspot check spots` finds
  one that a `.sh` or `.js` file writes out, and `openspot spot stats` lists each one that a run made.
- `color`, `clipboard`, `timer` and `attachment` are old names that still load and open nothing more. For a source of the
  panel's field, write `"attachment"` in [`places`](#where-a-spot-shows).
- The app refuses a spot with a use it doesn't know, and `openspot check spots` fails on it.

### Who may call

Only the person's own processes can reach the API. Openspot knows which spot makes each call by
[the link](protocol.md#the-link).

A button of a [peek](../show/peek.md) runs its `action=` as one `openspot` command, with the uses of the spot whose
sheet shows it, and starts no shell. A peek that the Timeline keeps still shows its spot's words after the spot is gone,
without each button that would run it.

A `secret` setting stays in the Keychain, under the spot's id and the setting's key, never in the config:

- Only its own spot reads it, with `setting get`. For another spot or Terminal, `setting get` prints `•••`,
  `setting list` prints `set`, and `setting set` fails.
- Only its row in Settings changes it. The row shows it after Touch ID or the password, which holds for 5 minutes, and a
  copy of it leaves the clipboard after 1 minute.
- Openspot removes it with the spot.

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
  `setting get --spot <id>`, fails, and so does one that can reach any spot, such as `timeline list --all`,
  `setting list`, `spot add` or `store update` with no ID. Your spot's calls on itself need no line.
- `[uses.app]` lists the calls your spot makes, such as `"panel press"`. Any other call of `app` fails.
- To read the timeline of another spot, name `timeline` beside `spots`. The spot's
  [level](../../TRUST.md#what-each-level-means) then counts it as reading. A spot's own timeline needs no use.
- `app` with a reason alone, or a table that lists `state backup`, `state restore` or `update install`, makes your spot
  Full Access, since these reach every spot's data or the app itself.

## [uses.open]

A spot that reads nothing of people's opens any link with no use. A spot that reads needs `open = "why"` in `[uses]`,
or `network` for any site, since a link can carry what it read. `[uses.open]` in its place names each site whose pages your spot opens, with why:

```toml
[uses.open]
"github.com" = "Opens your repo."
```

- [`open`](commands-keep.md#open) then opens only an `http` or `https` page of these sites. The sandbox keeps your
  program from opening another link by itself, unless your spot may reach any site.
- The review lists each site under Sends.
- `browser` is the old name of this use, and still works.

## [uses.network]

`network = "why"` in `[uses]` lets your spot reach any site. `[uses.network]` in its place names each site it reaches,
with why:

```toml
[uses.network]
"api.example.com" = "Reads the price of your coins."
"usage.example.com" = { why = "Reads your team's usage.", authorize = true }
```

- A spot that reads people's things must name its sites, or `openspot check spots` fails.
- Each key is a host, with its port when it has one, such as `"localhost:8792"`.
- Your program reaches these sites through Openspot, which sets [the proxy variables](protocol.md#the-link), so `curl` and
  most tools work as they are. A tool that ignores them reaches nothing.
- `env.fetch`, `openspot link read` and every other call refuse any other site. `env.fetch` follows a redirect only to
  these sites, and otherwise gives you the answer that redirects, such as a `302`.
- Your spot shows a [picture](blocks.md#pictures) from the web only from these sites, redirects too.
- People see "Sends to api.example.com" and your words when they add your spot. An update that adds a site asks again.

`authorize = true` lets your spot sign to that site as the person. The server checks the signature and decides what the
key may do:

- `env.fetch(url, { authorize: true })` carries an `Authorization: Nostr …` header, a
  [NIP-98](https://github.com/nostr-protocol/nips/blob/master/98.md) event that the person's account signs. A fetch
  without `authorize: true` is never signed.
- A shell spot gets the same header from [`openspot account authorize`](commands-panel.md#account-authorize), such as for
  `curl`.
- A [remote spot](../further/server.md#sign-each-word-as-you) whose server is that host signs each word the same way. An
  update of it signs only when the spot itself gives its server `authorize = true`. A restore reads it as anyone.
- `openspot spot browse` and `openspot spot add` sign their reads of a server of that host; see
  [spot browse](commands-spots.md#spot-browse).
- Openspot signs only to `https`. A Debug build also signs to `http://localhost`, and sends each fetch to
  `api.openspot.sh` to its own local server, signed as to `api.openspot.sh`.
- People see "Authorizes as you to usage.example.com" and your words when they add your spot. An update that adds a host
  asks again.

## Types

Each setting, input, output, value of an event and [field](blocks.md#fields) has a type:

| Type         | Taken by                     | A value is                                         |
| ------------ | ---------------------------- | -------------------------------------------------- |
| `text`       | All                          | Any text.                                          |
| `number`     | All                          | A number, such as `4` or `2.5`.                    |
| `url`        | All                          | An address with a scheme, such as `https://example.com`. |
| `date`       | All                          | An ISO 8601 day or time, such as `2026-11-22T09:00:00Z`. |
| `duration`   | All                          | A number of seconds, 0 or more.                    |
| `bool`       | All                          | `true` or `false`.                                 |
| `choice`     | All                          | One of its `options`.                              |
| `file`       | All                          | A path that starts with `/`.                       |
| `secret`     | All                          | Words, 8 characters or more. A setting [keeps them in the Keychain](#who-may-call). |
| `attachment` | An input, output or event    | A link, words or files; see [Take any kind](../connect/attachments.md#take-any-kind). |
| `pipe`       | An action's input or output  | A [stream of bytes](#pipe-inputs-and-outputs).     |
| `[item]`     | A setting                    | [Rows your spot gives](#item-the-rows-your-spot-gives). |
| `[channel]`  | A setting                    | The addresses of the [channels](../connect/channels.md) that people pick. Your spot can't set it. It counts as reading, so a spot that also sends to a site [Shares Your Data](../../TRUST.md#what-each-level-means). |
| `shortcut`   | A field                      | A key with modifiers, such as `cmd+shift+k`.       |

- A type in brackets is a list, such as `[file]` or `[choice]`. Each value is one line, with the key repeated. `pipe` has
  no list.
- An input `page` of type `attachment` comes as `input.page.url=`, `input.page.text=`, or `input.page.file=` once for each
  file. A [timer](commands-keep.md#timer-add) of the action takes the same, such as `page.url=https://example.com`.

### An input

A setting, an input, an output and a value of an event are each a type alone, such as `url = "url"`, or a table with these
keys:

| Key           | Taken by  | Is                                                                      |
| ------------- | --------- | ----------------------------------------------------------------------- |
| `type`        | All       | Required. One of the [types](#types).                                   |
| `default`     | All       | Its value until it's given one. Not for a list.                         |
| `options`     | All       | The values of a `choice`, which needs one at least.                     |
| `description` | All       | What it is. A form shows it as the placeholder.                         |
| `title`       | A setting | The words of its row. Default: its name, capitalised.                   |
| `icon`        | A setting | The icon of its row.                                                    |
| `pictures`    | A setting | For a `choice`: a folder of your spot with a picture of each option, named by the option, such as `looks/Sticker.jpg`, with `-` for a `/`. One beside it named `.dark`, such as `looks/Sticker.dark.jpg`, shows while the Mac is dark. |
| `takes`       | A setting | The kinds of file that a `file` or `[file]` setting takes, in the words of [`takes`](#takes) of an action. `["app"]` picks apps, starting in Applications, and `["folder"]` only folders. Default: any file or folder. |
| `writes`      | A setting | For a `file` or `[file]`: `false` lets your spot only read what people pick, and its page says so. Default: `true`, which lets it change the files too. |
| `required`    | An input  | `true` when each call must give it. Default: `false`.                   |
| `pattern`     | An input  | A regular expression that a `url`, a `text` or a `number` matches. |
| `private`     | An input  | `true` keeps its value out of the log of a spot server. Default: `false`. |

What an input takes, an output and a value of an event take too.

## [settings]

Each setting is one choice people make in your spot's Settings, with a type or the keys of [a table](#an-input):

```toml
[settings]
city = "text"
goal = { type = "number", default = 8, title = "Glasses a day" }
```

A setting with neither a value nor a `default` sends no line. Its type decides its row:

| Type                    | Row                                                                             |
| ----------------------- | ------------------------------------------------------------------------------- |
| `choice`                | A menu of its `options`. With `pictures`, a picture of each, and the picked one stands at the top of your spot's page. |
| `bool`                  | A switch.                                                                       |
| `file`                  | A button that picks a file or a folder in Finder, of the kinds that `takes` names. |
| `[file]`                | A list of files and folders, of the kinds that `takes` names, with a button to add one and to remove one. |
| `[channel]`             | A list of the channels people picked.                                           |
| `[item]`                | A section of [rows your spot gives](#item-the-rows-your-spot-gives).            |
| Any other list          | A text field that adds a value, and a button that removes the selected one.     |
| Any other type          | A text field. Return keeps the value, and an empty field removes it.            |

`float` is no setting but the key of your spot's float, which people change in Settings. It takes only a `default`, such
as `float = { default = "option+cmd+v" }`, which the float gets when people turn your spot on, unless Openspot,
another spot or macOS already uses it.

`sound = {}` is no setting either. It says that your spot sends [notifications with a sound](commands-show.md#notify), so its
Settings let people choose that sound and whether it repeats.

### `[item]`: the rows your spot gives

An `[item]` setting is a section with its `title`, its `description`, and a row for each item that the action of its name
prints, such as `[actions.senders]` for `senders`. [Keep a list in Settings](../remember/a-list-in-settings.md) builds
one. Openspot keeps no value of it, and sends no line.

- A row shows the item's `icon`, `title` and `detail`, and the switch of a `field` with `type=bool` whose `parent` is the
  item.
- `new=<action>` on the `role=list` box adds a + button, which runs that action. A `button` of the action with
  `scope=spot` gives + its `title`. An action with a `title` in `spot.toml` is also a command of the search, with a
  shortcut under Actions.
- The action may show a [form](../act/forms.md) in Settings. A form of only text fields stacks each title above its field,
  and a `readonly` field shows its value as code that people can select.
- A `button` with `shortcut=cmd+backspace` and `scope=item` adds a − button. It, or `⌘⌫`, runs that action with the
  selected row, after a toast of its `confirm` that people can undo.
- With neither button, the rows show with no table.
- Openspot runs the action again when the page opens, after each of these runs, and when your spot
  [keeps a cache value](commands-keep.md#cache-set) that changed.

## [actions.\<id\>]

Each action is one table, named by its id. When something runs it, Openspot runs `<program> <id>` with its inputs.
The caller waits for the outputs, a failure, or exit code 4 when people close what the action shows. An action with no
keys is one line, `[actions.trash]`.

Each word that a press runs needs a table here, except `press`, or `openspot check spots` fails: the `action=` of a
button, a field or an item, the id of a button or a field with no `action=`, and each `spot.send` of a view.

| Key                                       | Type         | Default         | What it does                                              |
| ----------------------------------------- | ------------ | --------------- | --------------------------------------------------------- |
| `title`                                   | Text         | None            | The words people run the action by. An action with no title runs only from a button, a view, a timer or another spot. |
| `detail`                                  | Text         | None            | A line under the title, in the `⌘K` menu, the search and `openspot spot actions`. |
| `icon`                                    | Text         | The spot's icon | The icon beside the title.                                |
| <a id="inputsname"></a>`inputs.<name>`    | [An input](#an-input) | None   | A value the action takes. [Ask for details in a form](../act/forms.md) shows how people fill it in. |
| <a id="outputsname"></a>`outputs.<name>`  | [An input](#an-input) | None   | A value the action gives back, as a key of its [`out=` answer](protocol.md#the-answer). |
| `close`                                   | Bool         | `true`          | The panel closes at the press. `false` keeps it open, as an action that shows a form or pushes a page needs. |
| <a id="confirm"></a>`confirm`             | Text         | None            | The words of a [toast that waits](#the-wait-of-confirm) before the action runs, written as what will happen. |
| `code`                                    | Letters      | None            | A short name that finds the action in the `⌘K` menu, such as `BC`. When the action has one number among its inputs, people can type it there too, as in `BC=75`, `bid 75` or `75`. The number has to match its `pattern`. When the number is its only input and has no `default`, the menu asks for it once people pick the action. |
| `wait`                                    | Text         | None            | What a toast says, such as `"Getting the page"`, when a press that closed the panel still runs after 3 seconds. |
| `destructive`                             | Bool         | `false`         | `true` shows the action in red in the `⌘K` menu, for one that deletes or removes, such as Uninstall…. |
| <a id="dry-run"></a>`dry-run`             | Bool         | `false`         | `true` lets an agent run the action [as a read first](#a-dry-run). |
| <a id="takes"></a>`takes`                 | List of text | None            | The kinds of value that the action's input takes: `image`, `video`, `audio`, `text`, `link`, `color`, `file`, `folder`, `spot`, a file ending such as `png`, or `*` for any file. See [How it takes it](../connect/attachments.md#how-it-takes-it). |
| <a id="offers"></a>`offers`               | List of text | None            | `["attachments"]` shows the action only for [an attachment](../connect/attachments.md#offer-an-action), and `["actions"]` in the `⌘K` menu of [other cards](#an-action-on-other-cards). |
| <a id="value"></a>`value`                 | Text         | None            | What each press hands your spot as `input.openspot.value`, such as a size. See [Actions people change](#actions-people-change). |
| <a id="changes"></a>`changes`             | Bool         | `false`         | `true` lets this action change each action that has a `value` or that your spot [adds](commands-keep.md#action-add), and add new ones. |
| <a id="timeout"></a>`timeout`             | Text         | None            | How long a call may [wait for its answer](#an-answer-that-comes-later), up to `24h`, such as `"10m"`. |
| `uses`                                    | Table        | None            | The [uses](#uses) that only this action needs, such as `{ paste = "Types the date." }`. The spot opens without them, and only this action waits for people to allow them. With `clipboard-read` here and not in `[uses]`, the action gets the clipboard only when people press it, so your spot counts as reading nothing. |

### `pipe` inputs and outputs

| A `pipe`  | Holds                                                                    | Your program                          |
| --------- | ------------------------------------------------------------------------ | ------------------------------------- |
| input     | The bytes that the caller of [`openspot run`](commands-spots.md#run) pipes in, or those of [an attachment](../connect/attachments.md#take-the-bytes) or a drop. | Reads it with [`openspot pipe in`](commands-spots.md#pipe-in), since its own stdin carries the protocol. |
| output    | What `openspot run` prints in place of the `out=` block. Run on an attachment or a drop, it replaces the clipboard when the action ends well: a picture as a picture, other bytes as text. | Sends it with [`openspot pipe out`](commands-spots.md#pipe-out). |

- A copied picture comes as its bytes, with no file written for it, a file as its bytes, and a link or a text as UTF-8.
- The input takes one file, not a folder.
- An action has one `pipe` input and one `pipe` output at most, and `openspot check spots` fails on a second.

### The wait of `confirm`

- A press shows a toast of its words, such as `Deleting the link.`, and a ring that empties over the Time to undo people
  set, 5 seconds by default. Then the action runs. A click on the toast or `⌥⌘O` undoes the press.
- When a list's action takes `cmd+backspace`, its row leaves the list at the press, and undo brings it back.
- A run by `openspot spot run` or by another spot doesn't wait. A quit during the wait drops the run.

### A dry run

`openspot spot run cleanup purge --dry-run` runs the action `purge` as a read with `input.openspot.dry-run=true`, so it
prints what it would do and changes nothing. A press of a person always runs the action itself, so give people
[a page of its own](../act/actions.md#show-what-it-would-do-first). An act that can be undone, such as a move to the
Trash, takes no dry run: it happens, and names what it moved.

### An answer that comes later

Give an action a `timeout` when a later act answers it, such as a press on your card:

```toml
[actions.add]
timeout = "24h"
```

- `timeout` is the limit of the call's run, in place of 60 seconds, and the caller keeps waiting. A call that outlives it
  ends with exit code 5, as an alert that no one answered does.
- In JavaScript, the action returns a promise, and a later call settles it; see [Limits](javascript-api.md#limits).
- Your card doesn't show the wait as work, unless the call prints a `title` or a `detail` to say what it does.

### The actions under an attachment

They come in this order:

1. Openspot's own actions for the value's type, in the order people keep; see
   [Put an action first](../use/hand-to-a-spot.md#put-an-action-first).
2. The actions whose `pattern` matches.
3. The rest.

When several actions take a drop, the `⌘K` menu opens with only those and the files as an attachment, and Return runs the
first.

### A sheet on an attachment

When an attachment or a drop runs an action, Openspot closes the panel first, so a paste or a key goes to the app in
front. An action that shows a form or a page then fails, since both need the panel. With `close = false`, Return opens
your sheet on the value instead:

- A spot with `places = []` has no sheet of its own, so its action runs, and can push a page while the panel stays.
- Until the sheet closes, each of its calls gets the value as the action would, and the attachment's app as
  `input.openspot.app=`. With every value at hand, your spot calls the action itself.
- The sheet shows Loading… until `show` answers.
- A [form](../act/forms.md) that `show` prints replaces the list. Return calls its action with its values and the
  attachment's value, and Save shows its `wait` until the action answers. Esc closes the sheet.
- With a [`pipe` input](#pipe-inputs-and-outputs), each call of the sheet gets only the value's title. The first call of
  the action that the form makes gets the bytes.

### Actions people change

- In your spot's Settings, people rename or remove each action that has a `value` and each action your spot adds.
- A click on the icon of one runs the action with `changes = true`, with the clicked action's id as `input.openspot.item=`
  and its value as `input.openspot.value=`. The `changes` action's own row runs it with neither.
- People can give one shortcut to several actions of your spot that have a `value`. They take turns: a press runs the
  program once, with the id of the first one and each value as its own `input.openspot.value=` line, in the order of
  Settings. Your program picks the next value.
- An action with `confirm` never takes turns.

[Let people add actions](../act/add-actions.md) builds one.

### An action on other cards

An action with `offers = ["actions"]` shows in the `⌘K` menu of other spots' cards, under your spot's name. A press
calls it with the card's spot id as `input.openspot.item=`. The menu lists your first three actions while it has room,
and typing finds the rest.

Words after `actions`, with commas between them, choose the cards, such as `["actions mine, on-panel"]`:

| Word                      | The action shows                                            |
| ------------------------- | ----------------------------------------------------------- |
| `mine`, `core`, `builtin` | On people's own spots, the ones that come with Openspot, or the app's own. |
| `on-panel`, `off-panel`   | Only on a spot that is on the panel, or off it.             |
| `on-desktop`, `off-desktop` | Only on a spot whose card is on the desktop, or could be.  |
| `desktop-front`, `desktop-back` | Only on a spot whose card on the desktop is in front of the windows, or behind them. |
| `off-float`               | Only on a spot with a sheet that isn't in a float.          |
| `over-sheet`              | Also while the sheet of the spot is open.                   |
| `running`                 | Only while the spot has a program running in the background. |
| `search`                  | Only when people type in the menu.                          |

People can take your spot's actions out of these menus and out of the ones of an attachment with its
[Context Menu switch](../use/the-panel.md#choose-where-a-spot-shows), or with
`openspot setting set --spot <id> menu false`.

### A spot with no sheet

- A spot with no sheet runs its first titled action when people press its card, and its `⌘K` menu lists the others.
- An action with a `required` input and no `default` for it gets no shortcut, no row in the spot's own `⌘K` menu, and never
  runs on Return, since a press has nothing to hand it.
- A spot whose only answers are titled actions or `search` gets a sheet only when `[on]` names an event or `every`, or
  `places` holds `"search"`.
- `sheet = false` says it for a spot that Openspot would give a sheet, such as one that only hears events.
- When a spot has a sheet and one action, Return on the sheet runs that action only when it closes the panel.

## [bindings]

A binding names one spot that your spot calls or hears:

```toml
[bindings]
picker = { spot = "reminders" }
```

- `spot` is the other spot's [`id`](#id), such as `reminders`, or `openspot/timeline` for a spot of the app.
- Your spot then runs `picker.<action>` and hears `picker.<event>`. It reaches no spot it doesn't bind. See
  [Talk to other spots](../connect/other-spots.md).
- A spot bound as `history` opens on `⌘Y` in place of the Timeline.

## [events.\<name\>]

Each table is one event your spot sends with `openspot emit`. Each key is one value of the event, a type or the keys of
[an input](#an-input):

```toml
[events.streak]
days = "number"
```

## [on]

`[on]` says when Openspot runs your spot on its own. Each key is off until you set it:

```toml
[on]
every = 60
"openspot.power.change" = true
```

Each key runs the word of the same name, or `show` where [Events](protocol.md#events) says so:

| Key                            | Value                      | Runs                                                       |
| ------------------------------ | -------------------------- | ---------------------------------------------------------- |
| `every`                        | Seconds, such as `60`      | Again and again while the spot shows.                      |
| `schedule`                     | A list of cron lines, such as `["0 9 * * 1-5"]` | At each line, shown or not.           |
| `command`                      | A list of words, such as `["hex"]` | When people type `/hex` in the panel's search. Each word starts with a letter, and holds only letters, digits, `-` and `_`. |
| `search`                       | `true`                     | As people type in the panel's search; see [Answer as people type](../react/typing.md). |
| `"openspot.<event>"`           | `true`, or [a regex](protocol.md#events) | When Openspot sends the event, or only when its value matches. |
| `"openspot.calendar.change"`, `"openspot.reminders.change"` | `true`, or `{ days = 30 }` | On a change in the days ahead that your spot reads, where day 1 is today. `true` means 14 days. Openspot watches the most days that any spot names. |
| `"openspot.attachment.pick"`   | A regex of the front app's bundle ID, or `"browsers"` | When Tab picks your source's attachment; see [Give a value](../connect/a-source.md#give-a-value). |
| `"openspot.cache.<name>"`      | An age: a number with `s`, `m`, `h` or `d`, such as `"1d"` | When a read finds the cache missing or older; see [Keep a copy that goes old](../remember/cache.md). |
| `"<binding>.<event>"`          | `true`                     | When a spot you bind sends the event.                      |
| `"openspot.parts"`             | `true`                     | Nothing. Your server may answer a sheet with [a page in parts](protocol.md#a-page-in-parts). |
| `skip-while-hidden`            | A list of events of `[on]` | Nothing. Each event it names comes [only while the spot shows](protocol.md#when-an-event-reaches-your-spot). |

In a spot with the use `attachment`, `"openspot.panel.open"` takes only `true`.

## [authors]

`[authors]` names the accounts that may publish the next version of your spot, beside you:

```toml
[authors]
alice = "5e297f06b331235ea62f9854d099835e0725e09a0e12fae0c9135b7ea62ccd51"
```

- Each value is an account ID, since a handle can move to another account. The key is only a name for people who read the
  file. [`openspot author add`](commands-spots.md#author-add) finds the ID of a handle and writes the line.
- An Openspot too old to know authors keeps the version it has when an author publishes.
- The list counts once you sign a release with it. [Who owns the spot](spot-file.md#who-owns-the-spot) says what an author
  can do.

## Names

The name of an action, a binding, an event or a setting holds no space, and the name of a binding or an event holds no dot.
A dot in the name of an action puts it in a submenu, so `[actions."star.week"]` shows in the submenu of `star`.
`openspot check spots` fails on a name that breaks a rule, and on a reserved word.

### Reserved words

| Word                                                                      | Kept from  |
| ------------------------------------------------------------------------- | ---------- |
| `show`, `press`, `search`, `every`, `schedule`, `drag`, `command`         | Every name |
| `openspot`, `data`, and each word that starts with `openspot.`            | Every name |
| `icon`, `menubar`, `attachment`, `menu`, `open`, `float`, `search`, `search-items`, `panel`, `panel-shortcut`, `tray`, `enabled`, `alias`, `files`, any `key.<action>`, and each of Openspot's own settings but its theme, such as `slow` | A setting |
| `clock`, `timer`                                                          | A binding. `[on]` skips its events as unknown keys. |
