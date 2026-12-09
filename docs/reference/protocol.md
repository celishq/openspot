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
link    for each openspot command the program starts
```

The words run, read, act, link and server mean what [the glossary](../../GLOSSARY.md#what-a-spot-is-made-of) says.

Your program and Openspot need four things from each other, and each has one way:

| Need                          | Way                                                                       |
| ----------------------------- | ------------------------------------------------------------------------- |
| A request comes in            | The word in argv and its inputs on stdin, then the end of stdin. See [The words](#the-words). |
| An answer goes out            | Frames on stdout, with `end=` when the caller can go on. Stderr and the exit code say why a run failed. See [The answer](#the-answer). |
| Your program reaches Openspot | The `openspot` command, from your program or any program it starts. `openspot calls` gets later words this way. See [The link](#the-link). |
| A process ends                | It lives until it exits. Openspot stops a read that nobody wants, and Stop, the spot's removal and Openspot's end stop the rest. See [How a run ends](#how-a-run-ends). |

The protocol has these parts:

| Part                                         | Holds                                          |
| -------------------------------------------- | ---------------------------------------------- |
| [Lines](#lines)                              | How a block and a frame are written.           |
| [The answer](#the-answer)                    | The four kinds of answer.                      |
| [The words](#the-words)                      | When each word comes, its mode and its inputs. |
| [How a run ends](#how-a-run-ends)            | Failures and time limits.                      |
| [The link](#the-link)                        | How a command finds your spot, and the variables. |
| [Serve later calls](#serve-later-calls)      | The lines of a spot that keeps running.        |
| [The shell helper](#the-shell-helper)        | The functions of `$OPENSPOT_SH`.               |
| [Versions](#versions)                        | What each version keeps.                       |

## Lines

- `key=value` is one line. It splits at the first `=`.
- The first key is the kind of the block and its id, such as `item=4120`.
- `parent=<id>` puts the block inside the block with that id.
- A line ends with a new line. A carriage return before it is no part of the line.
- A blank line, or a line of only spaces, ends a block.
- `---` ends a frame. Openspot draws each frame as it comes. An empty frame changes nothing.
- A frame over 32 MB stops the process, and its call fails.
- Text is UTF-8. A byte that isn't UTF-8 shows as `�`.
- Openspot cuts terminal escapes, such as a colour code, from what your program prints.
- `\n` and `\\` are a new line and a backslash inside a value. A backslash before anything else is an error:
  `openspot check` reports it, and Openspot shows the backslash as it came.
- A key with an empty value is there, and its value is empty. A block draws an empty value as none, and a key with
  an empty value in a later frame clears that key.
- The same key again adds one more value of a list, such as each `keywords=` of an item. A value never holds a list.
- A value from data, such as a file name, must not add a line. Print it with `esc` or `openspot_kv` of the
  [shell helper](#the-shell-helper), or make sure it has no new line.

### Later frames

- The first frame replaces what shows.
- A later frame that starts with `frame=` replaces what shows too.
- A later frame without it changes only the blocks it prints.
- A known id changes only the keys it prints. A new id joins the end.

## The answer

The first block of an answer starts with one of four keys, which says what the answer is. Before it, a frame may start
with a block `call=<n>`, and any block may be `end=<n>`; see [What goes out](#what-goes-out). These two count only as
the first key of a block.

### frame=

Blocks to draw. Its value is the route of its sheet, empty for the first sheet.

The rest of its first block is its [head](blocks.md#the-head).

### form=

A form for the inputs of an action, in place of `frame`, such as `form=rename`.

- Its fields are the action's inputs, and Return calls the action.
- The rest of its first block is its [head](blocks.md#the-head).
- [Ask for details in a form](../act/forms.md) shows one.

### out=

The outputs of an action, as data. It draws nothing.

```ini
out=
path=/tmp/a.png
tag=red
tag=work
```

- Each other key is one of the action's [outputs](spot-toml.md#actionsid), by its name.
- A list repeats its key.
- The caller gets this block, through `openspot run` or `env.<binding>.<action>()`.
- A view that asks people something, such as a picker, ends its call with `spot.send`. The action's next run answers
  `out=`.

### error=

A failure, with the message people see.

`link=<url>` names a page that helps fix it.

## The words

Openspot runs your program with a word, such as `ports.sh press`. Each word runs in one of two modes:

- A **read** prints a frame and changes nothing. A [command that changes the Mac](../../app/Help/commands.md#the-commands-that-fail-in-a-read)
  fails in it.
- An **act** may change the Mac, and the Timeline keeps it.

An event that runs `show` is a read, and an event with a handler of its own is an act.

### When each word comes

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
| `openspot.panel.away`       | read | To a [server](#serve-later-calls), when nothing shows your spot anymore. |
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

- Without `openspot.sheet.open` in `[on]`, an open of your sheet runs `show` again only when the last run was 5 seconds
  ago or more.
- `openspot.calendar.change` and `openspot.reminders.change` come once after a burst of changes, such as a sync. They
  come only once people allow Openspot to read Calendar or Reminders.
- A cron line of `schedule` missed while the Mac slept runs once when it wakes.

### How often search comes

How often Openspot runs `search` depends on how your spot runs:

| Your spot                     | Openspot asks                                                       |
| ----------------------------- | ------------------------------------------------------------------- |
| A JavaScript file             | At each key, inside the app.                                        |
| Any other program             | Once typing pauses for 100 ms, with only the latest query.          |

For any other program, Openspot also stops the earlier run before it starts the next; see [How a run ends](#how-a-run-ends).

### What each word gets

Openspot sends a word's inputs on stdin, then your settings as `setting.<name>=` lines.

- An input you declare comes as `input.<name>=`.
- Each input Openspot adds comes under `input.openspot.`, such as `input.openspot.query=`; see
  [Reserved words](spot-toml.md#reserved-words).

Each word gets these inputs. The table drops `openspot.` from each input Openspot adds, so `query` comes as
`input.openspot.query=`.

| Word                      | Inputs                                                           |
| ------------------------- | ---------------------------------------------------------------- |
| `show`                    | `event` and `route`; see [Inputs of show](#inputs-of-show).      |
| `search`                  | `query`, the text; `alt`.                                        |
| `openspot.sheet.text`     | `value`, the text; `alt`.                                        |
| `openspot.sheet.more`     | `after`, the id of the last item; `value`, the search text.      |
| `press`                   | `item`; `item.data.<key>`.                                       |
| `drag`                    | `item`, once for each item.                                      |
| `command`                 | `name`, the word; `text`, the rest of the line.                  |
| `schedule`                | `cron`, the line; `late`, the seconds since it was due.          |
| `<action>`                | Its own inputs; `item`; `value`; `dry-run`.                      |
| `openspot.setting.change` | `name`, the setting.                                             |
| `openspot.app.front`      | `value`, the app's bundle ID.                                    |
| `openspot.attachment.pick` | `value`, the front app's bundle ID.                             |
| `openspot.app.update`     | `value`, the new version.                                        |
| `openspot.access.change`  | `value`, the permission, such as `screen`.                       |
| `openspot.power.change`   | `value`: `ac`, `battery` or `ups`.                               |
| `openspot.disk.mount`     | `value`, its path.                                               |
| `openspot.device.connect` | `value`, its name.                                               |
| `openspot.system.load`    | `cpu` and `memory`, each a percent.                              |
| `<binding>.<event>`       | The event's values, as the sender declares them in [`[events]`](spot-toml.md#eventsname). |
| Any other word or event   | None.                                                            |

- `alt` comes once for each query people may have meant, such as in another keyboard layout.
- `openspot.sheet.more` prints the next items, or nothing at the end.
- `item` of `press` is the id of the selected block of any kind. `item.data.<key>` comes for each `data.*` key of an
  item.
- `item` of an action comes from a selected block, and `value`, the new value, from a field.
- `dry-run=true` comes only in a [dry-run](spot-toml.md#dry-run).
- Files that people drop, pick or hand on with Tab come to an action's input of type `[file]`; see
  [How it takes it](../connect/attachments.md#how-it-takes-it).

### Inputs of show

- `openspot.event` is the event that ran it: `openspot.panel.open`, `openspot.sheet.open`, `openspot.spot.want` or
  `openspot.spot.change`.
- `openspot.route` is the sheet, empty for the first.
- `openspot.value` is the bundle ID of the front app, on `openspot.panel.open`.
- `openspot.query`, on `openspot.sheet.open`, is the text the opener typed in the sheet's field, such as with
  `openspot spot open <id> --query <text>`.

### When an event reaches your spot

An event of the Mac reaches your spot only while it shows. These always come:

- `openspot.app.launch`, `openspot.app.update` and `openspot.spot.install`;
- an event of a spot you bind;
- every event, for a spot with the use `timeline`.

### What a reaction may do

A reaction may call the actions of a spot it binds, run the commands its uses allow, and write its own data.

It opens a sheet or a form only when an act of a person started its chain, such as an install or a press in another
spot. A reaction to the Mac, a timer or a schedule runs the [`notify` command](commands-show.md#a-notification) instead. See
[What a reaction may do](../react/mac-events.md#what-a-reaction-may-do).

### After an install

`openspot.spot.install` comes once when people install your spot from the Store, a `.spot` file or an `openspot://`
link. It comes after Openspot puts the spot on top of the panel and selects its card.

`openspot spot add`, New spot and the spots of a first launch don't send it.

A sheet or a window opens only when the handler runs `openspot spot open`, with any id. A sheet or a form already open
in the panel stays, and the panel then doesn't open on your spot. See
[Set up after an install](../remember/settings.md#set-up-after-an-install).

## How a run ends

A run fails when it prints `error=`, exits with a code other than 0, or is a `show` that prints nothing but writes to
stderr.

- People see the `error` message, or else the last line on stderr.
- A `show` that writes nothing at all shows Nothing here yet.
- The Timeline keeps each failure with the whole run, under `spot:<id>` and `tag:failure`.
- The caller of an action gets the exit codes of [How a command ends](commands.md#how-a-command-ends).

A run lives until your program exits. To answer before then, print a frame `end=0`. It ends the call: the caller gets the
last frame before it as the answer, and the panel goes on. If your program never prints `end=0`, its exit counts as one.
After `end=`, each frame updates your spot's card. [`openspot spot log`](commands-build.md#spot-log) keeps the call up to its `end=`, and then
one more record of what came after it, or of the exit when it failed.

```ini
out=

---
end=0
---
frame=
title=Done
---
```

Each way a call or a process ends, and what your program gets:

| What happens                                                        | What your program gets                                  |
| ------------------------------------------------------------------- | ------------------------------------------------------- |
| It prints `end=<n>`.                                                | Nothing. The call ends, and the process goes on.        |
| It exits.                                                           | Nothing. Its first word ends as with `end=0`, and each later call that's still open fails. |
| Nobody wants the first word's answer before its `end=`: a newer read of the same kind replaces a read, or the panel closes. | A stop of the process. |
| Nobody wants a later call's answer.                                 | A block `stop=<n>`; see [What comes in](#what-comes-in). |
| Nothing shows your spot anymore.                                    | The word `openspot.panel.away`, for a server. Nothing ends. |
| A run prints nothing by its limit.                                  | A stop of the process, and the call fails.              |
| People press Stop in the card's `⌘K` menu.                          | A stop of the process.                                  |
| The spot is removed, or the file of a server changes.               | A stop of the process.                                  |
| Openspot quits or crashes.                                          | A stop of the process.                                  |

A call that's open when its process stops fails, and Openspot drops each frame that comes for it after its end.

An act keeps running when the panel closes, and so does any run after its `end=`. Two presses of one action run two
processes. While an act's process runs, after its `end=` too, its card shows that it runs, unless the process
[serves later calls](#serve-later-calls). After the program exits, Openspot leaves the programs it started alone until
Openspot quits. [On macOS](protocol-macos.md#a-process-and-its-group) says how a stop works.

| Run                                 | Limit to its first frame       |
| ----------------------------------- | ------------------------------ |
| `show`                              | 10 seconds.                    |
| Any other run                       | 60 seconds.                    |
| A run that waits on people, such as a form | None.                   |

These limits are defaults; see [Versions](#versions).

## The link

Your program reaches Openspot only through the `openspot` command. Each `openspot` command your program starts, and each
one that a program it starts runs, carries the link of its call, so Openspot knows which spot and which call asks. A
command has the rights of the call whose link it carries, such as a press of a person.

- Each call has its own link. The first word's link is `OPENSPOT_LINK`, which each process your program starts inherits.
  Don't read or write it yourself, except to [serve later calls](#what-comes-in): what it holds may change.
- The first word's link lasts until your program exits, so work after its `end=0` can still run `openspot`. After
  `end=0` it has only your spot's own rights: what a run that no person started may do. The link of a later call ends
  with that call.
- Openspot takes a link only from your program and the programs it starts, and only until your program exits, even
  when a program it started in the background still runs. So an app your spot opens can't use it.
  [On macOS](protocol-macos.md#a-process-and-its-group) says how Openspot knows them.
- A call that runs in a process of its own, such as one the running app hands back, has only the rights of your spot's
  process.

Your program gets these variables:

| Variable          | Is                                                                 |
| ----------------- | ------------------------------------------------------------------ |
| `OPENSPOT_ID`     | The id of your spot.                                               |
| `OPENSPOT_DATA`   | The folder where your spot keeps what lasts.                       |
| `OPENSPOT_SH`     | The path of the shell helper.                                      |
| `OPENSPOT_SWIFT`  | The path of the [Swift helper](../further/swift.md#serve-later-calls-in-swift). |
| `OPENSPOT_LINK`   | The link of the first word, which the `openspot` command uses.     |
| `OPENSPOT_PROTOCOL` | The version of the protocol that Openspot speaks, as `<major>.<minor>`, such as `1.0`. |

The `openspot` command is on the `PATH`. [On macOS](protocol-macos.md#variables) gives the rest of the `PATH` and the
locale.

## Serve later calls

Your program can answer its first word, end the call with `end=0`, and keep running to answer your spot's later words.
[Keep your spot running](../further/serving.md) shows a spot that does.

### What comes in

Your program runs `openspot calls`, which prints each later call as one block: `call=` with a number, `token=` with
the link of the call, `arg=` with the word and once more for each other argument, then the lines that its stdin would
hold as a first word, and a blank line.

```ini
call=7
token=6F1C2E9A-…
arg=openspot.system.load
input.openspot.cpu=12
input.openspot.memory=40
```

- `openspot calls` first prints a blank line once it serves. Read it before you end the first word, so that a word
  that comes right after the end reaches this process and starts no second one.
- Set `OPENSPOT_LINK` to the call's `token=` while you answer it, so that each `openspot` command of the call has the
  rights of that call.
- A block `stop=7` asks your program to stop that call.
- `openspot.panel.away` comes when nothing shows your spot anymore. Exit then, unless your spot has work to finish.
- `openspot calls` prints calls until it ends. Then the next word starts your program again.

### What goes out

Your program answers on its own stdout in frames, each ended by `---`.

```ini
call=7

frame=
title=CPU 12%
---
end=7
---
```

- A block `call=7` at the start of a frame gives that frame to call 7, and no other frame.
- A frame with no `call=` belongs to the first word while it's open, and else to no call.
- `---` ends a frame. Openspot draws it, and the call goes on.
- A block `end=<n>` ends the call. Its last frame is its answer, and the caller stops waiting.
- The first word is call 0, so `end=0` ends it. `end=` with no number is the same as `end=0`.
- Openspot drops a frame or an `end=` for a call that isn't open, such as one it stopped or one that ended.
- A call that's still open when your program or its `openspot calls` ends fails.
- A frame of no call, such as a new list after `end=7`, shows at once while the panel stays open.
- After a press that closes the panel, a frame of no call waits until the panel has closed, so the panel closes on
  the list it had. A list printed inside that press's call is its answer, and keeps the panel open on it.

### What a server does

A program in any language serves well when it:

1. reads the blank line of `openspot calls` before it prints `end=0`;
2. starts each frame of a later call with `call=<n>`, and ends the call with `end=<n>`;
3. writes each frame in one write, so that no line of another frame lands inside it;
4. sets `OPENSPOT_LINK` to the call's `token=` while it answers that call;
5. stops the work of a call at `stop=<n>`, and prints nothing more for it;
6. exits at `openspot.panel.away` once it has no work left.

`openspot check` sends your spot a later word, and reports a frame of that call without `call=<n>`, a call without
`end=<n>`, and a process that's still running after `openspot.panel.away`.

### When a server runs

- A spot has one server at a time. Another process's `openspot calls` fails while one serves, so that process
  finishes its first word and then ends.
- `openspot calls` fails in a run whose first word Openspot stopped before its `end=`, such as a press that a newer
  press replaced, since Openspot no longer reads what it prints.
- The calls of a server have no time limit.
- Openspot stops a server as [How a run ends](#how-a-run-ends) says. After a change of its file, the next word starts it
  again, and a spot that hears `openspot.app.launch` starts again at once.
- A server that fails 3 times in one minute starts no more until its file changes.
- With `"openspot.app.launch" = true` in [`[on]`](spot-toml.md#on), it starts when Openspot starts, and serves until it
  quits.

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
| `openspot_foot <act> <title> <leave> <title> [wait]` | Prints the buttons at the foot of a sheet: the act on `⌘⏎`, when titled, then one that leaves. |
| `openspot_paste <text>`                      | Pastes the text into the front app. It needs `paste` in `[uses]`.               |
| `openspot_calls <function> "$@"`             | Runs the function for the first word, then for each later word; see [Keep your spot running](../further/serving.md). |

## Versions

This is protocol `1.0`. A spot without the [`protocol`](spot-toml.md#protocol) key is protocol 1. A version is two whole
numbers, the major and the minor, so 1.10 comes after 1.9. Your program reads the version of Openspot in
`OPENSPOT_PROTOCOL`.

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

Protocol 1.0 freezes only what the reference specifies:

- this page: the word in argv, the lines on stdin, the process link and the exit codes;
- the [lines of a frame](#lines);
- the [nine kinds of block and their keys](blocks.md);
- the [types](spot-toml.md#types) and `spot.toml`;
- the [words Openspot calls](#the-words);
- the [rules of each version](#the-rules-of-each-version);
- the lines of [serving later calls](#serve-later-calls).

These are not frozen:

- The commands and the Swift API of a view only grow, and never change a word, but aren't frozen whole.
- [The protocol on macOS](protocol-macos.md): signals, process groups, stdin and the variables of the system.
- The commands for tests, such as `panel press`, `panel key` and `panel type`, aren't part of the protocol and may change.
- The time limits, the pause in typing, each size limit and the size of a peek are defaults, and may change in any
  version.

### A word Openspot doesn't know

An older Openspot can meet words of a newer minor version, and a newer one can meet mistakes. `openspot check` fails on
each word it doesn't know. When Openspot loads or reads such a word:

- It skips an unknown key in `spot.toml` or in a frame, and logs it once, so a spot for 1.2 runs on 1.0.
- It draws an unknown kind of block as the block's title and detail.
- It refuses a spot with an unknown use.
- It refuses a spot whose `protocol` has a newer major version, and says "Update Openspot".
