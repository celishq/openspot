# The protocol

The protocol is how Openspot and your program talk. Openspot runs the program with a word, sends its inputs on stdin,
and reads the lines it prints. [Blocks](blocks.md) lists what each block draws.

One run of [Ports](../first-spot.md), when people open the panel, looks like this:

```text
argv    ports.sh show
stdin   input.openspot.event=openspot.panel.open
        input.openspot.value=com.apple.Terminal
stdout  frame=
        title=Ports

        item=4120
        title=:3000
        detail=node
exit    0
link    the process group of the run, for each openspot command the program starts
```

## Lines

- `key=value` is one line, which splits at the first `=`. An empty value is no value.
- The first key is the kind of the block and its id, such as `item=4120`.
- `parent=<id>` puts the block inside the block with that id.
- A blank line ends a block.
- `---` ends a frame. Openspot draws each frame as it comes.
- `\n` and `\\` are a new line and a backslash inside a value.
- The same key again adds one more value of a list, such as each `keywords=` of an item. A value never holds a list.
- A value from data, such as a file name, must not add a line. Print it with `esc` or `openspot_kv` of the
  [shell helper](#the-shell-helper), or make sure it has no new line.

### Later frames

- The first frame, and each later one that starts with `frame=`, replaces what shows.
- A later frame without `frame=` changes only the blocks it prints: a known id changes only the keys it prints, and a new
  id joins the end.
- When people change a field while `show` runs, Openspot drops the frames it still prints, then runs `show` again with the
  new values.

## The answer

The first block of an answer starts with one of four keys, which says what the answer is.

| Key | What it is |
| --- | ---------- |
| <a id="frame"></a>`frame=` | Blocks to draw. Its value is the route of its sheet, empty for the first sheet. |
| <a id="form"></a>`form=` | A form for the inputs of an action, in place of `frame`, such as `form=rename`. |
| <a id="out"></a>`out=` | The outputs of an action, as data. It draws nothing. |
| <a id="error"></a>`error=` | A failure, with the message people see. To offer a page that fixes it, see [How a run ends](#how-a-run-ends). |

- The rest of the first block of a `frame=` or a `form=` is its [head](blocks.md#the-head). A head alone, with no other
  block, that an act or a job prints changes your card's title and detail at once.
- The fields of a `form=` are the action's inputs, and Return calls the action. [Ask for details in a form](../act/forms.md)
  shows one.

#### The outputs of an action

```ini
out=
path=/tmp/a.png
tag=red
tag=work
```

- Each other key is one of the action's [outputs](spot-toml.md#actionsid), by its name. A list repeats its key.
- The caller gets this block, through `openspot run` or `env.<binding>.<action>()`.
- A view that asks people something, such as a picker, ends its call with `spot.send`. The action's next run answers
  `out=`.

## The words

Openspot runs your program with a word, such as `ports.sh press`. Each word runs in one of two modes:

- A **read** prints a frame and changes nothing. A [command that changes the Mac](commands.md#the-commands-that-fail-in-a-read)
  fails in it.
- An **act** may change the Mac, and the Timeline keeps it.

### When each word comes

Each input that Openspot adds comes under `input.openspot.`, so `query` below is `input.openspot.query=`.

| Word                       | Mode | When it comes                                                | Inputs                                   |
| -------------------------- | ---- | ------------------------------------------------------------ | ---------------------------------------- |
| `show`                     | read | When Openspot needs what the spot shows, and on [an event](#events) that runs it. | [Inputs of show](#inputs-of-show) |
| `search`                   | read | As people type in the panel's search.                        | `query`: the text; `alt`                 |
| `every`                    | read | Each `every` seconds while your spot shows.                  | None                                     |
| `openspot.attachment.pick` | read | When Tab first picks your source's attachment in an open.    | `value`: the front app's bundle ID       |
| `openspot.cache.<name>`    | act  | When a read finds the cache missing or old.                  | None                                     |
| `press`                    | act  | At a press of a selected block with no `action=`.            | `item`; `item.data.<key>`; `text`: what people typed after the name of [an item that takes text](blocks.md#an-item-that-takes-text) |
| `drag`                     | act  | When people drag out items that have a `file`.               | `item`: once for each item               |
| `command`                  | act  | At `/<word>` in the panel's search. A run that prints nothing closes the panel as it ends. | `name`: the word as `spot.toml` has it, also after people rename it; `text`: the rest of the line |
| `schedule`                 | act  | At each cron line, and once at the wake for a line missed while the Mac slept. | `cron`: the line; `late`: the seconds since it was due |
| `<action>`                 | act  | When people, a button, a field, an item, a view, a timer or another spot run it. A [dry run](spot-toml.md#dry-run) of it is a read. | Its own; `item`; `item.data.<key>`; `text`, as in `press`; `value`; `dry-run`; `title`, `site`, `description` and `app` of an attachment |
| `openspot.setting.change`  | act  | At `openspot setting change <name>`, for a setting not `secret` and with no `options`. | `name`: the setting |
| `<binding>.<event>`        | act  | When a spot you bind sends the event.                        | The event's values, as its sender declares them in [`[events]`](spot-toml.md#eventsname) |

### What each word gets

Openspot sends a word's inputs on stdin, then your settings as `setting.<name>=` lines. An input you declare comes as
`input.<name>=`.

| Input             | Is                                                                                              |
| ----------------- | ----------------------------------------------------------------------------------------------- |
| `item`            | The id of the selected block of any kind.                                                       |
| `item.data.<key>` | Each `data.*` key of that block, and of a [button](blocks.md#buttons).                          |
| `value`           | In an action, the new value of a field, or the value of each action that [shares the pressed shortcut](spot-toml.md#actions-people-change). |
| `title`, `app`    | The attachment's title, and the bundle ID of the app it came from, if any.                      |
| `site`, `description` | What the page of an attachment says of itself, if anything.                                 |
| `dry-run`         | `true`, only in a [dry run](spot-toml.md#dry-run).                                              |
| `alt`             | Once for each query people may have meant, such as in another keyboard layout.                  |
| `route`           | The sheet, with each word that a pushed sheet runs.                                             |
| `for`             | The id of the spot that shows your view with [`openspot run`](commands-spots.md#run), with each word of that view. |

Files that people drop, pick or hand on with Tab come to an action's input of type `[file]`; see
[How it takes it](../connect/attachments.md#how-it-takes-it).

### Inputs of show

- `event` is the event that ran it: `openspot.panel.open`, `openspot.sheet.open`, `openspot.spot.want` or
  `openspot.spot.change`.
- `route` is the sheet, empty for the first.
- `value`, on `openspot.panel.open`, is the bundle ID of the front app.
- `query`, on `openspot.sheet.open`, is the text the opener typed in the sheet's field, such as with
  `openspot spot open <id> --query <text>`.
- `sort`, once people sorted a [list with columns](blocks.md#a-list-with-columns), is the key of the column, with a `-` before
  it from the last to the first. `openspot.sheet.text` and `openspot.sheet.more` get it too.

### How often search comes

How often Openspot runs `search` depends on how your spot runs:

| Your spot                     | Openspot asks                                                       |
| ----------------------------- | ------------------------------------------------------------------- |
| A JavaScript file             | At each key, inside the app.                                        |
| A program with `stay = true`  | At each key, over the link to the running program.                  |
| Any other program             | Once typing pauses for 100 ms, with only the latest query.          |

For any other program, Openspot also ends the earlier run before it starts the next.

### Events

Name an event in [`[on]`](spot-toml.md#on) to hear it. An event with yes under Regex takes a regex there in place of
`true`, such as `"openspot.power.change" = "^battery$"`, and then comes only when its `value` matches. An event with
yes under Skip may come [only while the spot shows](#when-an-event-reaches-your-spot).

| Event                       | Mode | When it comes                                               | Inputs                                 | Regex | Skip |
| --------------------------- | ---- | ----------------------------------------------------------- | -------------------------------------- | ----- | ---- |
| `openspot.panel.open`       | read | At each open of the panel, and once at start. Runs `show`.  | [Inputs of show](#inputs-of-show)      | yes   | yes  |
| `openspot.sheet.open`       | read | At each open of your sheet. Runs `show`.                    | [Inputs of show](#inputs-of-show)      | no    | yes  |
| `openspot.spot.want`        | read | When a card or the search first shows your spot in an open. Runs `show`. | [Inputs of show](#inputs-of-show) | no | yes |
| `openspot.sheet.text`       | read | At each change of your sheet's search text.                 | `value`: the text; `alt`               | no    | yes  |
| `openspot.sheet.more`       | read | When people scroll near the end of your sheet's list. Print the next items, or nothing at the end. | `after`: the id of the last item; `value`: the search text | no | yes |
| `openspot.clipboard.change` | read | When the clipboard changes.                                 | None                                   | no    | yes  |
| `openspot.app.front`        | read | When another app comes to the front.                        | `value`: the app's bundle ID           | yes   | yes  |
| `openspot.app.update`       | read | When Openspot has an update ready, or has found one while Update automatically is off. | `value`: the new version | yes | yes |
| `openspot.app.launch`       | read | Once when Openspot starts.                                  | None                                   | no    | yes  |
| `openspot.access.change`    | read | When a macOS permission turns on or off, once Openspot has read it before. | `value`: the permission, such as `screen` | yes | yes |
| `openspot.spot.install`     | act  | Once [after an install](#after-an-install).                 | None                                   | no    | yes  |
| `openspot.store.verdict`    | read | When an admin approves or rejects a release of your spot. `openspot store releases` says the verdict. A Mac you just signed in on gets none for an older verdict. | `value`: the id of your spot | yes | yes |
| `openspot.store.update`     | read | When the Store has an update of a spot you have.            | `value`: how many of your spots have one | yes | yes  |
| `openspot.store.proposal`   | read | When someone proposes a release. Only an admin gets it.     | None                                   | no    | yes  |
| `openspot.screen.wake`      | read | When the screen wakes.                                      | None                                   | no    | yes  |
| `openspot.system.load`      | read | Every 5 seconds by default.                                 | `cpu` and `memory`: each a percent     | no    | yes  |
| `openspot.power.change`     | read | When the power source or the battery's percent changes.     | `value`: `ac`, `battery` or `ups`      | yes   | yes  |
| `openspot.disk.mount`       | read | When a disk mounts.                                         | `value`: its path                      | yes   | yes  |
| `openspot.device.connect`   | read | When a USB device connects.                                 | `value`: its name                      | yes   | yes  |
| `openspot.calendar.change`  | read | When a calendar entry from yesterday through your days changes. | None                               | no    | yes  |
| `openspot.reminders.change` | read | When a reminder due through your days, or done since yesterday, changes. | None                      | no    | yes  |
| `openspot.folder.change`    | act  | When a file or folder comes to, leaves or is renamed in a folder people chose in the settings of your spot. | `value`: the path of the folder that changed | yes | no |
| `openspot.window.open`      | act  | When a window of an app opens. Needs the use `windows`.     | `value`: the app's bundle ID           | yes   | no   |
| `openspot.window.close`     | act  | When a window of an app closes, also when the app quits. Needs the use `windows`. | `value`: the app's bundle ID | yes | no |
| `openspot.channel.message`  | act  | When a message comes to a [channel](../connect/channels.md) that people picked for your spot, or changes. | `value`: the text; `message`: its id; `version`: names its words as they are now; `channel`: its name; `address`; `sent`; `wait`: until when its sender waits | yes | no |
| `openspot.channel.remove`   | act  | When its sender takes a message back.                       | `message`, `channel`, `address` and `sent`; `wait`: when the taking back names it | no | no |
| `openspot.mac.sleep`        | act  | Before the Mac sleeps. The sleep waits for the run, 6 seconds at most. Needs the use `power`. | None | no | no |
| `openspot.mac.wake`         | act  | When the Mac wakes in full.                                 | None                                   | no    | no   |
| `openspot.display.sleep`    | act  | When a display goes dark: asleep, unplugged or turned off.  | `value`: the display's name            | yes   | no   |
| `openspot.display.wake`     | act  | When a display lights and a person is there, not when a notification lights it. | `value`: the display's name | yes | no |

- Without `openspot.sheet.open` in `[on]`, an open of your sheet runs `show` again only when the last run was 5 seconds
  ago or more.
- `openspot.calendar.change` and `openspot.reminders.change` come once after a burst of changes, such as a sync, and only
  once people allow Openspot to read Calendar or Reminders.
- Each window and each message of a channel starts a run of its own, also while an earlier one goes on.

#### Sleep and displays

- `openspot.mac.sleep` and `openspot.mac.wake` come only with a full wake, not when the Mac wakes by itself, such as
  for Power Nap.
- After `openspot.mac.sleep`, each display counts as dark, so a wake brings `openspot.display.wake` alone.
- When you wake the Mac while it falls asleep and then touch nothing, macOS finishes the sleep with no word to any app.
  Openspot then runs `openspot.mac.sleep` once more, 3 seconds before, and that sleep doesn't wait.

#### Windows

- A window is a normal window or a dialog of an app in the Dock. A menu, a tooltip, a sheet and a floating panel are none.
- A window that people hide or minimize stays open.
- When you turn a spot on, the windows that are open bring no event. A window on another Space that Openspot hasn't seen
  yet brings none when it closes.
- No event comes while the screen is locked.

#### Folders

- Openspot watches each folder in a setting whose [`takes`](spot-toml.md#settings) names `folder`, and nothing inside its
  subfolders.
- One event comes for a burst of changes. A hidden file, such as `.DS_Store`, and a change inside a file bring none.

#### Messages of a channel

- Several spots may take one channel, and each gets every message.
- A changed message comes again with the same `message` and a new `version`. A message also comes again when Openspot
  quits before the run ends, with the same `version`.
- While no spot that people allow takes a message, Openspot holds it. A spot allowed later doesn't get what another spot
  took.
- The log of a spot that takes channels keeps the time and the result of each run, and none of its input, its frames or
  its errors.

### When an event reaches your spot

Each event of your `[on]` reaches your spot, whether it shows or not. To skip events that only change what your spot
draws, name them in `skip-while-hidden`:

```toml
[on]
"openspot.system.load" = true
"openspot.power.change" = true
skip-while-hidden = ["openspot.system.load", "openspot.power.change"]
```

An [event](#events) with no under Skip always comes, and a spot that names one in `skip-while-hidden` doesn't load. In a
spot that [had no review](../use/review.md#a-spot-that-had-no-review), its first run waits until people allow it, as a
`schedule` does.

### What a reaction may do

A reaction may call the actions of a spot it binds, run the commands its uses allow, and write its own data.

It opens a sheet or a form only when an act of a person started its chain, such as an install or a press in another
spot. In a reaction to the Mac, a timer or a schedule, a command that would open one fails, and
[`openspot notify`](commands-show.md#a-notification) reaches people there:

```text
a press in Focus ─▶ finish ─▶ emit finished ─▶ Streak's reaction    may open a sheet
an install ─▶ openspot.spot.install ─────────▶ your reaction        may open a sheet
openspot.power.change, every, schedule ──────▶ your reaction        notify only
```

### After an install

`openspot.spot.install` comes once when people install your spot from the Store, a `.spot` file or an `openspot://`
link. It comes after Openspot puts the spot on top of the panel and selects its card.

`openspot spot add`, New spot and the spots of a first launch don't send it.

A sheet opens only when the handler runs `openspot spot open`, with any id. A sheet or a form already open
in the panel stays, and the panel then doesn't open on your spot. See
[Set up after an install](../show/how-to-start.md#set-up-after-an-install).

## How a run ends

A run answers when your program exits. A program it started in the background, such as `long-job &`, keeps running
after the answer, holds the link, and ends on its own. When Openspot quits or crashes, it ends each of them.

#### The background job

- Your spot has one such job at a time. A new one ends the one before.
- Its card shows as `active` while the job runs, unless your spot prints `active=` itself.
- Stop in the card's ⌘K menu ends it, and so does a change to your spot or its removal.
- A frame that it prints after the answer changes your card, as a later frame does. The newest frame shows.
- What it writes to stderr after the answer goes to your spot's Timeline when it ends.

A run fails when it prints `error=`, exits with a code other than 0, or is a `show` that prints nothing but writes to
stderr.

#### What a failure shows, and where it goes

- People see the `error` message, or else the last line on stderr.
- To offer a page that fixes the failure, print `link=<url>` in the `error=` block. A script that exits with a code
  other than 0 and writes its message to stderr prints `link=<url>` as a block of its own.
- A `show` that writes nothing at all shows Nothing here yet.
- The Timeline keeps each failure with the whole run, under `spot:<id>` and `tag:failure`.
- The caller of an action gets the exit codes of [How a command ends](commands.md#how-a-command-ends).
- A program that your script starts reads the script's stdin. To stop that, close it with `</dev/null`, as in
  `curl "$url" </dev/null`.

Openspot stops a run that goes over its limit:

| Run                                 | Limit                          |
| ----------------------------------- | ------------------------------ |
| `show`, `search`, `every`, and an [event](#events) whose mode is read | 10 seconds to its first block. |
| Any other run                       | 60 seconds with no block; each block starts them again. |
| A run that waits on people, such as a form | None.                   |

These limits are defaults; see [Versions](#versions).

## The link

Openspot starts each run in a process group of its own, and knows by the group, not by the variables of the process,
which spot and which run each `openspot` command comes from.

- Each process your program starts joins its group. One that leaves it, such as with `setsid`, an app your spot opens, and
  one that Foundation's `Process` starts in a group of its own are no longer your spot; see
  [Call openspot from a program](../further/swift.md#call-openspot-from-a-program).
- The link ends when the last process of the run ends.
- A call that runs in a process of its own, such as one the running app hands back, has only the rights of your spot's
  process.

Your program gets these variables:

| Variable          | Is                                                                 |
| ----------------- | ------------------------------------------------------------------ |
| `OPENSPOT_ID`     | The id of your spot.                                               |
| `OPENSPOT_DATA`   | The folder where your spot keeps what lasts.                       |
| `OPENSPOT_SH`     | The path of the shell helper.                                      |
| `OPENSPOT_STAYS`  | `1` when your program stays, with `stay = true`.                   |
| `TMPDIR`          | Your spot's own temporary folder.                                  |
| `https_proxy`, `http_proxy`, `all_proxy` | The way to the sites of [`[uses.network]`](spot-toml.md#usesnetwork), set only when your spot lists them. Each also comes in capitals. |
| `PATH`            | The folder of the `openspot` command, the `PATH` Openspot started with, `/opt/homebrew/bin`, `/usr/local/bin`, `/usr/bin`, `/bin`, `/usr/sbin` and `/sbin`, in this order. It lacks the paths of your login shell. |
| `LC_ALL`          | `en_US.UTF-8`.                                                     |

## Stay framing

A spot with [`stay = true`](spot-toml.md#stay) runs once. In a shell script, `openspot_serve` of
[the shell helper](#the-shell-helper) reads and prints these lines for you.

### What comes in

Each word comes on stdin as one block: `call=` with a number, `arg=` with the word, then its inputs and settings, and a
blank line.

```ini
call=7
arg=openspot.system.load
input.openspot.cpu=12
input.openspot.memory=40
```

- A block `stop=7` asks the program to stop that call.
- When Openspot closes stdin, end the program and each program it started.

### What goes out

The program answers in frames, each ended by `---`.

```ini
call=7
---
frame=
title=CPU 12%
---
end=7
---
```

- A frame `call=7` starts the answer to that call. Openspot draws each frame after it as part of the call, until a frame
  `end=7`.
- The last frame before `end=7` is the answer, and the caller stops waiting.
- A frame outside a call, such as a new list after `end=7`, shows at once while the panel stays open.
- A press closes the panel at once, unless it has `close=false` or `close=done`. A frame printed after it waits until the panel
  has closed, so the panel closes on the list it had. A form or a pushed page after it fails, and a toast says so.

### When a stay runs

- The program runs while the spot shows: while the panel is open with its card, or while it's in the menu bar.
- When nothing shows the spot, Openspot closes its stdin, and only that. Your program may finish its work, then exit.
  Until it exits, it is your spot's job, as in [How a run ends](#how-a-run-ends).
- When people click outside the panel and soon open it again, the sheet shows the last answer at once. Meanwhile,
  Openspot starts the program again and asks it.
- With `"openspot.app.launch" = true` in [`[on]`](spot-toml.md#on), it runs from when Openspot starts until it quits.

## A spot on a server

When [`main`](spot-toml.md#the-program) is an address, Openspot sends one `POST` to it for each word. The body holds the
lines that a script reads on stdin, after the word as `arg=`:

```ini
arg=show
input.openspot.route=tokyo
setting.zone=UTC
```

- The server answers with the lines of a frame, as a script prints them.
- A `secret` setting stays on the Mac.
- When the server answers anything but 200, the card shows the `error` of its JSON answer, such as
  `{ "error": "This server has no spot cities." }`.
- When the server can't be reached, the card says so, and the next word tries again.
- `openspot spot log <id>` shows each call as its address, its status and its time, such as
  `POST https://example.com/spots/cities · 200 · 0.11 s`.
- When the spot gives its server [`authorize = true`](spot-toml.md#usesnetwork), each word carries an
  `Authorization: Nostr …` header that the person's account signs. With no account on the Mac, the card says so, and
  Openspot sends nothing.
- The server lists its spots in `GET /spots`. It lists a private spot there, and serves its `spot.toml`, only to a signed
  read of an account whose role opens the spot, and answers 404 to anyone else.

### A page in parts

With `"openspot.parts" = true` in `[on]`, a `show` of the sheet gets `input.openspot.parts=true`. The server may then answer
with two frames: first what it has, where each group and item that still comes says `loading=true`, then `---` and the whole
page. Openspot shows the first at once. A page that already shows keeps its old items where the first frame says `loading`.

## The shell helper

`. "$OPENSPOT_SH"` reads stdin once and gives you these functions. After that, read stdin only with `value` or
`openspot_input`.

| Function                                     | Does                                                                          |
| -------------------------------------------- | ----------------------------------------------------------------------------- |
| `value <name>`                               | Prints each value of an input, such as `value openspot.item.data.path`, or of a line, such as `value setting.city`. |
| `openspot_input`                             | Prints stdin as it came.                                                      |
| `openspot_has <name>`                        | Succeeds when stdin holds the input or the line, even empty, as a form's fields come. |
| `esc <text>`                                 | Prints words as one value, with `\n` and `\\`.                                 |
| `openspot_kv <key> <value>`                  | Prints one line, with its value escaped.                                      |
| `openspot_item <id> <title> [detail] [icon] [key=value]...` | Prints a blank line, then one `item` block; `press=<title>` adds its `button=press`. |
| `openspot_items [kind]`                      | Prints a block for each line of stdin: id, title, detail, icon and `key=value` fields, split by tabs; `press=<title>` as in `openspot_item`. |
| `openspot_words <id> <words> <detail> [parent] [class]` | Prints a `text` of the words, then a `text` of `<id>-detail` in the detail's font and colour. |
| `openspot_group <id> <title> [parent]`       | Prints a group of a list: its heading, `<id>-head` in `font-section`, then its `box`. |
| `openspot_value <key> <text>`                | Prints each value of a key in a text, such as what a command printed.         |
| `openspot_rows <key>...`                     | Prints a line of tab-separated values for each block of stdin.                |
| `openspot_keep <file> [text]`                | Writes the text, or stdin, to the file whole, so a stop never leaves half of it. |
| `openspot_toggle <file> <line>`              | Adds the line to the file when the file lacks it, and takes it out when it holds it. |
| `openspot_size <kb>`                         | Prints a size in KB in the largest unit that holds it, such as `1 MB` or `3.1 GB`. |
| `openspot_tilde <path>`                      | Prints the path with your home folder at its start written as `~`. |
| `openspot_foot <act> <title> <leave> <title> [wait]` | Prints the buttons at the foot of a sheet: the act on `⌘⏎`, when titled, then one that leaves. |
| `openspot_paste <text>`                      | Pastes the text into the front app. The clipboard then takes back what it held. It needs `paste` in `[uses]`. |
| `openspot_serve <function> "$@"`             | Runs the function for each word; see [Keep your spot running](../further/staying.md). |

## Versions

This is protocol `1`. A spot without the [`protocol`](spot-toml.md#protocol) key is protocol 1.

### What a version may change

- A minor version, such as 1.1, only adds: a word Openspot calls, a command, a use, a kind of block, a class or a key.
- A word never changes what it means, and a cut word is never used again.
- A change that breaks a spot would be protocol 2.

### The rules of each version

1. Each word of Openspot with a dot starts with [`openspot.`](spot-toml.md#reserved-words), such as
   `openspot.sheet.more`. The words of 1.0 without one, such as `show` and `press`, keep their names.
2. Each new kind of block has a dot, such as `chart.line`. A spot's own ids and views never have a dot.
3. Each name has one owner. A spot's keys on an item live under `data.`: `data.path=` comes back as
   `input.openspot.item.data.path`. Each input Openspot adds lives under `input.openspot.`. Openspot never names a key
   `data.*`, and a spot never names an input `openspot`.
4. A list repeats its key, once per value. A value holds no commas, tabs or `k=v` pairs.

### What 1.0 freezes

Protocol 1.0 freezes what the reference specifies: this page, the [nine kinds of block and their keys](blocks.md), the
[types](spot-toml.md#types) and `spot.toml`, and the exit codes. It leaves out:

- The commands and the Swift API of a view, which only grow and never change a word.
- The commands for tests, such as `panel press`, `panel key` and `panel type`, which may change.
- The time limits, the pause in typing, each size limit and the size of a peek, which are defaults and may change in any
  version.

### A word Openspot doesn't know

An older Openspot can meet words of a newer minor version, and a newer one can meet mistakes. `openspot check` fails on
each word it doesn't know. When Openspot loads or reads such a word:

- It skips an unknown key in `spot.toml` or in a frame, and logs it once, so a spot for 1.2 runs on 1.0.
- It draws an unknown kind of block as the block's title and detail.
- It refuses a spot with an unknown use.
- It refuses a spot whose `protocol` has a newer major version, and says "Update Openspot".
