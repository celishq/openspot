# The protocol

The protocol is how Openspot and your program talk. It's frozen: protocol 1.0 holds every rule here, on every system.
[The protocol on macOS](protocol-macos.md) says how Openspot keeps these rules on the Mac, and isn't frozen.

Your program and Openspot need four things from each other, and each has one way:

| Need                          | Way                                                                       |
| ----------------------------- | ------------------------------------------------------------------------- |
| A request comes in            | The word in argv, its inputs on stdin, then the end of stdin. See [The words](#the-words). |
| An answer goes out            | Frames on stdout, split by `---`, with `end=<n>` when the caller can go on. Only `error=` or an exit code other than 0 is a failure; stderr only says why. See [The answer](#the-answer). |
| Your program reaches Openspot | The `openspot` command, with the token of its call in `OPENSPOT_LINK`. The `calls` command hands your program later calls and events. See [The link](#the-link) and [Serve later calls](#serve-later-calls). |
| A process ends                | It lives until it exits. Openspot stops a read that nobody wants. An act, and any call after its end, keeps running. When your program exits, Openspot stops each process it started that's still running. See [How a call ends](#how-a-call-ends). |

The words run, process, call, read, act, link, token, server and event mean what
[the glossary](../../GLOSSARY.md#what-a-spot-is-made-of) says.

## One exchange

Openspot is on the left, your spot on the right. CPU trend draws a chart of the CPU, answers a search, and keeps its
points in memory while the panel is open:

```text
Openspot                                         your spot
  the panel, the sheets, the events                cpu-trend.sh, and each program it starts
  the token of each call that's open               OPENSPOT_LINK, the token of call 0

argv    cpu-trend.sh show                  ──▶   call 0 starts, with token t0
stdin   input.openspot.event=…, then its end ──▶
                                           ◀──   stdout   frame= … ---
                                           ◀──   runs openspot calls, with t0
calls   serve=1.0                          ──▶   it's the server now
                                           ◀──   stdout   end=0 ---          call 0 ends, t0 ends
calls   call=1, token=t1, arg=search, …    ──▶   call 1 starts
                                           ◀──   runs openspot notify, with OPENSPOT_LINK=t1
                                           ◀──   stdout   call=1 frame= … ---
                                           ◀──   stdout   end=1 ---          call 1 ends, t1 ends
calls   call=2, token=t2, arg=search, …    ──▶   call 2 starts
calls   stop=2                             ──▶   it stops the work of call 2, t2 ends
calls   event=openspot.system.load, …      ──▶   no number, no token, no answer
                                           ◀──   stdout   frame= … ---       a frame of no call
calls   event=openspot.panel.away          ──▶
                                           ◀──   exit 0                     Openspot stops what's left
```

The protocol has these parts:

| Part                                         | Holds                                          |
| -------------------------------------------- | ---------------------------------------------- |
| [Lines](#lines)                              | How a block and a frame are written.           |
| [The answer](#the-answer)                    | The four kinds of answer, and the end of a call. |
| [The words](#the-words)                      | When each word comes, its mode and its inputs. |
| [The link](#the-link)                        | How a command reaches Openspot, with which rights. |
| [Serve later calls](#serve-later-calls)      | The lines of a process that takes later calls. |
| [How a call ends](#how-a-call-ends)          | Every way a call or a process ends, and the limits. |
| [Versions](#versions)                        | How the protocol grows, and what each version keeps. |

## Lines

Your program and Openspot write the same lines: what comes on stdin, what your program prints, and what the `calls`
command prints.

- Text is UTF-8. A byte order mark at the start of the stream is no part of it.
- A line ends at a line feed. One carriage return right before it is no part of the line.
- `key=value` is one line. It splits at the first `=`. A key with an empty value is there, and its value is empty.
- A blank line is only an empty line. It ends a block.
- `---` alone on a line ends a frame.
- Any other line without `=` is an error.
- The same key again adds one more value of a list, such as each `keywords=` of an item. A value never holds a list.

### Escapes

A value holds three escapes, and only these: `\\` is a backslash, `\n` a line feed and `\r` a carriage return. A
backslash before anything else is an error.

Whatever writes a value from data, such as a file name, writes each backslash, line feed and carriage return as its
escape, so the value never adds a line. Openspot does so for each input, and so do `esc` and `openspot_kv` of
[the shell helper](protocol-macos.md#the-shell-helper).

### Blocks and frames

- The first key of a block is its kind and its id, such as `item=4120`.
- `parent=<id>` puts the block inside the block with that id.
- An id names one block of a sheet, whatever its kind.
- Openspot draws each frame as it comes. An empty frame changes nothing.
- A process writes one frame at a time, so no line of another frame lands inside it.

### Later frames

- The first frame replaces what shows.
- A later frame that starts with `frame=` replaces what shows too.
- A later frame without it changes only the blocks it prints.
- A known id changes only the keys it prints. A new id joins the end.
- A key of a list in a later frame replaces the whole list.
- A later frame that gives a known id another kind is an error.

### The marks of a call

`call=<n>` and `end=<n>` are reserved keys. They count on any line of a frame, and they're no part of a block. `<n>` is
a decimal number with no leading zero. [The end of a call](#the-end-of-a-call) says what they do.

### Errors

`openspot check` fails on each error of these lines. Openspot skips what holds it: the line, or the block that changed
its kind.

## The answer

The first block of an answer starts with one of four keys, which says what the answer is.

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
- A view that asks people something, such as a picker, ends its call with `spot.send`. The action's next call answers
  `out=`.

### error=

A failure, with the message people see. `help=<url>` names a page that helps fix it:

```text
error=Openspot can't reach Music.
help=x-apple.systempreferences:com.apple.preference.security?Privacy_Automation
```

### The end of a call

Your program answers a call in frames, and `end=<n>` ends it: the caller gets the call's last frame as the answer, and
goes on. The first word is call 0, and `end=` with no number is the same as `end=0`. When your program exits, each call
it hasn't ended ends.

To answer at once and keep working, end the call, then work:

```text
out=

---
end=0
---
frame=
title=Done
---
```

- A frame belongs to the call that its `call=<n>` names, or else its `end=<n>`. A frame with neither belongs to call 0
  while call 0 is open, and else to no call. A frame that names two calls is an error.
- Openspot drops a frame or an end of a call that isn't open, such as one that ended or that Openspot stopped.
- A frame of no call, such as a new list after the end, shows at once while the panel stays open.
- After a press that closes the panel, a frame of no call waits until the panel has closed, so the panel closes on the
  list it had. A list printed inside that press's call is its answer, and keeps the panel open on it.

## The words

Openspot runs your program with a word, such as `ports.sh press`. Each word runs in one of two modes:

- A **read** prints a frame and changes nothing. A [command that changes the Mac](../../app/Help/commands.md#the-commands-that-fail-in-a-read)
  fails in it.
- An **act** may change the Mac, and the Timeline keeps it.

### When each word comes

Each event that your spot names in [`[on]`](spot-toml.md#on) runs a word of its own name, as an act. `show` runs again
for the reasons of [When show runs again](#when-show-runs-again), which aren't events.

| Word                        | Mode | When it comes |
| --------------------------- | ---- | ------------- |
| `show`                      | read | When Openspot needs what the spot shows. |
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
| `openspot.access.change`    | act  | When a permission of the system turns on or off, once Openspot has asked for it before. |
| `openspot.spot.install`     | act  | Once after an install; see [After an install](#after-an-install). |
| `openspot.screen.wake`      | act  | When the screen wakes. |
| `openspot.system.load`      | act  | Every 5 seconds by default. |
| `openspot.power.change`     | act  | When the power source or the battery's percent changes. |
| `openspot.disk.mount`       | act  | When a disk mounts. |
| `openspot.device.connect`   | act  | When a USB device connects. |
| `openspot.calendar.change`  | act  | When a calendar entry from yesterday through your days changes. |
| `openspot.reminders.change` | act  | When a reminder due through your days, or done since yesterday, changes. |
| `<binding>.<event>`         | act  | When a spot you bind sends the event. |

- `openspot.calendar.change` and `openspot.reminders.change` come once after a burst of changes, such as a sync. They
  come only once people allow Openspot to see Calendar or Reminders.
- A cron line of `schedule` missed while the computer slept runs once when it wakes.
- One more event, `openspot.panel.away`, comes only to a [server](#serve-later-calls), when nothing shows your spot
  anymore.

### When show runs again

`show` runs again for each of these reasons, as a read. It gets the reason as `input.openspot.event`. A reason runs
`show` only when your spot names it in [`[on]`](spot-toml.md#on), except `openspot.spot.change`.

| Reason                  | When it comes |
| ----------------------- | ------------- |
| `openspot.panel.open`   | At each open of the panel, and once at start. |
| `openspot.sheet.open`   | At each open of your sheet. |
| `openspot.spot.want`    | When a card or the search first shows your spot in an open. |
| `openspot.spot.change`  | When your spot's files or settings change. |

Without `openspot.sheet.open` in `[on]`, an open of your sheet runs `show` again only when the last `show` was 5
seconds ago or more.

### How often search comes

How often Openspot runs `search` depends on how your spot runs:

| Your spot                     | Openspot asks                                                       |
| ----------------------------- | ------------------------------------------------------------------- |
| A JavaScript file             | At each key, inside the app.                                        |
| Any other program             | Once typing pauses for 100 ms, with only the latest query.          |

A newer `search` makes the one before it a read that nobody wants; see [How a call ends](#how-a-call-ends).

### What each word gets

Openspot sends a word's inputs on stdin, then your settings as `setting.<name>=` lines, then the end of stdin.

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
| `openspot.app.front`      | `value`, the app's id.                                           |
| `openspot.attachment.pick` | `value`, the id of the front app.                               |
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
- [On macOS](protocol-macos.md#ids-and-permissions), the id of an app is its bundle ID.

### Inputs of show

- `openspot.event` is the reason that ran it, from [When show runs again](#when-show-runs-again).
- `openspot.route` is the sheet, empty for the first.
- `openspot.value` is the id of the front app, on `openspot.panel.open`.
- `openspot.query`, on `openspot.sheet.open`, is the text the opener typed in the sheet's field, such as with
  `openspot spot open <id> --query <text>`.

### When an event reaches your spot

An event of the computer reaches your spot only while it shows. These always come:

- `openspot.app.launch`, `openspot.app.update` and `openspot.spot.install`;
- an event of a spot you bind;
- every event, for a spot with the use `timeline`.

### What a reaction may do

A reaction may call the actions of a spot it binds, run the commands its uses allow, and write its own data. These are
your spot's own rights.

It opens a sheet or a form only when an act of a person started its chain, such as an install or a press in another
spot. A reaction to the computer, a timer or a schedule runs the [`notify` command](commands-show.md#a-notification)
instead. See [What a reaction may do](../react/mac-events.md#what-a-reaction-may-do).

### After an install

`openspot.spot.install` comes once when people install your spot from the Store, a `.spot` file or an `openspot://`
address. It comes after Openspot puts the spot on top of the panel and selects its card.

`openspot spot add`, New spot and the spots of a first launch don't send it.

A sheet or a window opens only when the handler runs `openspot spot open`, with any id. A sheet or a form already open
in the panel stays, and the panel then doesn't open on your spot. See
[Set up after an install](../remember/settings.md#set-up-after-an-install).

## The link

Your program reaches Openspot only through the `openspot` command. Each command carries a link: the token of a call,
from the process of a run of your spot. So Openspot knows which spot asks, and with the rights of which call.

- Each call has a token of its own, call 0 too. It carries the rights of its call, such as those of a person's press,
  and it ends when its call ends.
- Openspot puts the token of call 0 in `OPENSPOT_LINK`, which each program your program starts inherits.
- For a later call, set its token as `OPENSPOT_LINK` in the environment of each command you run for that call, never in
  your program's own environment, since two calls can be open at once.
- A command whose token has ended, or that carries none, has only your spot's own rights, of
  [What a reaction may do](#what-a-reaction-may-do), as long as it comes from a process of your spot's run.
- Openspot takes a command as your spot's only while your program runs, and only from its run's processes. So an app
  your spot opens can't use it. [On macOS](protocol-macos.md#a-run-and-its-processes) says how Openspot knows them.
- Don't keep a token, or hand it to another program: what it holds may change, and it ends with its call.

Your program gets these variables:

| Variable          | Is                                                                 |
| ----------------- | ------------------------------------------------------------------ |
| `OPENSPOT_ID`     | The id of your spot.                                               |
| `OPENSPOT_DATA`   | The folder where your spot keeps what lasts.                       |
| `OPENSPOT_LINK`   | The token of call 0.                                               |

`openspot` is on the `PATH`. [On macOS](protocol-macos.md#variables) gives the rest of the variables.

## Serve later calls

Your program can answer its first word, end call 0, and keep running to answer your spot's later words, so it keeps
its values in memory or pays for a slow start once. A process that does is your spot's server.
[Keep your spot running](../further/serving.md) shows one.

### What comes in

While call 0 is open, your program runs the `calls` command of `openspot`:

```text
openspot calls
```

It prints, until it ends:

- first `serve=<version>`, the version of the protocol that Openspot speaks, such as `serve=1.0`, once your process is
  the server;
- a block for each later call: `call=<n>`, then `token=` with the call's token, then `arg=` with the word and once more
  for each other argument, then the lines that stdin would hold for that word;
- a block `stop=<n>` when nobody wants call `n` anymore;
- a block `event=<name>` for each event your spot hears, then the lines that stdin would hold for it.

```text
serve=1.0

call=7
token=6F1C2E9A…
arg=search
input.openspot.query=cpu

stop=7

event=openspot.system.load
input.openspot.cpu=12
input.openspot.memory=40
```

- Read `serve=` before you end call 0, so that a word that comes right after the end reaches this process and starts
  no other.
- An event has no number, no token and no answer. A command you run for it has your spot's own rights, and a frame you
  print for it is a frame of no call.
- At `stop=<n>`, stop the work of call `n` and print nothing more for it. Its token has ended.
- `openspot.panel.away` comes when nothing shows your spot anymore. Exit then, unless your spot has work to finish.
- Skip each line and each block that you don't know.

### What goes out

Your program answers each later call on its own stdout, in frames, as [The end of a call](#the-end-of-a-call) says:

```text
call=7
frame=
title=CPU 12%
---
end=7
---
```

- Mark each frame of a later call with its `call=<n>`, and end the call with `end=<n>`.
- Write each frame whole, one at a time.
- A call that's still open when your program or its `calls` command ends fails.

### When a server runs

- A spot has one server at a time. The `calls` command of another process fails while one serves, so that process
  answers its first word and ends.
- The `calls` command fails when call 0 isn't open, such as a read that Openspot stopped.
- The calls of a server have no time limit.
- Openspot stops a server as [How a call ends](#how-a-call-ends) says. The next word starts your program again.
- With `"openspot.app.launch" = true` in [`[on]`](spot-toml.md#on), a server starts when Openspot starts, and serves until
  it quits.

## How a call ends

A call fails when its program prints `error=` for it, or exits with a code other than 0 while the call is open.
Stderr only says why.

- People see the `error` message, or else the last line on stderr.
- A `show` that prints nothing shows Nothing here yet.
- The Timeline keeps each failure with the whole call, under `spot:<id>` and `tag:failure`.
- The caller of an action gets the exit codes of [How a command ends](commands.md#how-a-command-ends).
- An exit with a code other than 0 after `end=0` fails no call, and [`openspot spot log`](commands-build.md#spot-log)
  keeps it.

Each way a call or a process ends, and what your program gets:

| What happens                                                        | What your program gets                                  |
| ------------------------------------------------------------------- | ------------------------------------------------------- |
| It prints `end=<n>`.                                                | Nothing. Call `n` ends, its token ends, and the process goes on. |
| It prints `error=`.                                                 | Nothing. The call fails.                                |
| Your program exits with 0.                                          | A stop of each process it started that's still running. If call 0 is open, it ends as with `end=0`, and each later call that's open fails. |
| Your program exits with another code.                               | A stop of each process it started that's still running. Each call that's open fails. |
| Nobody wants a read of call 0 before its end: a newer read of the same kind replaces it, or the panel closes. | A stop of the process. |
| Nobody wants a read of a later call before its end.                 | A block `stop=<n>`.                                     |
| Nobody waits for an act, or for any call after its end.             | Nothing. It keeps running.                              |
| Nothing shows your spot anymore.                                    | For a server, the event `openspot.panel.away`. Nothing ends. |
| A call prints no frame by its limit.                                | A stop of the process, and the call fails.              |
| People press Stop in the card's `⌘K` menu.                          | A stop of the process.                                  |
| The spot is removed, or the file of a server changes.               | A stop of the process.                                  |
| Openspot quits or crashes.                                          | A stop of the process.                                  |

- A stop ends the process and each process it started. It may come with no notice, so keep each file whole at each
  moment, as `openspot_keep` of [the shell helper](protocol-macos.md#the-shell-helper) does.
- A call that's open when its process stops fails, and its token ends.
- Two presses of one action run two processes. While an act's process runs, after its end too, its card shows that it
  runs, unless the process is a server.

| Call                                | Limit to its first frame       |
| ----------------------------------- | ------------------------------ |
| `show`                              | 10 seconds.                    |
| Any other call                      | 60 seconds.                    |
| A call that waits on people, such as a form | None.                  |
| A later call of a server            | None.                          |

These limits are defaults; see [Versions](#versions).

## Versions

This is protocol 1.0. A version is two whole numbers, the major and the minor, so 1.10 comes after 1.9. A spot without
the [`protocol`](spot-toml.md#protocol) key speaks 1.0.

### How the protocol grows

- A new feature adds a key of a frame, a kind of block or a command, never another way to talk.
- A program skips each line, key and kind of block that it doesn't know, on stdin and from the `calls` command.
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

- this reference: the four needs, the word in argv, the lines on stdin, the link, the exit codes and the ends of a call;
- the [lines](#lines) and the [lines of a server](#serve-later-calls);
- the [nine kinds of block and their keys](blocks.md);
- the [types](spot-toml.md#types) and `spot.toml`;
- the [words Openspot calls](#the-words);
- the [rules of each version](#the-rules-of-each-version).

These are not frozen:

- [The protocol on macOS](protocol-macos.md): signals, process groups, ids, permissions, the `PATH` and the helpers.
- The commands and the Swift API of a view only grow, and never change a word, but aren't frozen whole.
- The commands for tests, such as `panel press`, `panel key` and `panel type`, aren't part of the protocol and may change.
- The time limits, the pause in typing, each size limit and the size of a peek are defaults, and may change in any
  version.

### A word Openspot doesn't know

An older Openspot can meet words of a newer minor version, and a newer one can meet mistakes. `openspot check` fails on
each word it doesn't know. When Openspot loads such a word:

- It skips an unknown key in `spot.toml` or in a frame, and logs it once, so a spot for 1.2 runs on 1.0.
- It draws an unknown kind of block as the block's title and detail.
- It refuses a spot with an unknown use.
- It refuses a spot whose `protocol` has a newer major version, and says "Update Openspot".
