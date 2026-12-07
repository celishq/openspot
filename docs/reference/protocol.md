# The protocol

The protocol is how Openspot and your program talk. Openspot runs the program with a word, sends its inputs on stdin,
and reads the lines it prints:

```text
  Openspot                                         your program
     |  argv[1]: the word, such as press              |
     |  stdin: input.* lines, then setting.* lines    |
     | ---------------------------------------------> |
     |                                                |
     |  stdout: the answer, in key=value lines        |
     | <--------------------------------------------- |
     |  the exit code                                 |
     | <--------------------------------------------- |
     |                                                |
     |  fd 11, or OPENSPOT_LINK: the link that the    |
     |  openspot command takes back to Openspot       |
```

This page specifies each part of that exchange. [Blocks](blocks.md) lists what each block draws.

## Lines

- `key=value` is one line. It splits at the first `=`.
- The first key is the kind of the block and its id, such as `item=4120`.
- `parent=<id>` puts the block inside the block with that id.
- A blank line ends a block, and `---` ends a frame. Openspot draws each frame as it comes.
- `\n` and `\\` are a new line and a backslash inside a value. An empty value is no value.
- The same key again adds one more value of a list, such as each `keywords=` of an item. A value never holds a list.

The first frame replaces what shows, and so does a later one that starts with `frame=`. A later frame without it changes
only the blocks it prints. A known id changes only the keys it prints, and a new id joins the end.

A value from data, such as a file name, must not add a line. Print it with `esc` or `openspot_kv` from the
[shell helper](#the-shell-helper), or make sure it has no new line.

## The answer

The first block of an answer starts with one of four keys, which says what the answer is:

- `frame=` is blocks to draw. Its value is the route of its sheet, empty for the first sheet.
- `form=` is a form for the inputs of an action, in place of `frame`; see [Forms](#forms).
- `out=` is the outputs of an action, as data. It draws nothing.
- `error=` is a failure, with the message people see. `link=<url>` names a page that helps fix it.

The rest of the first block of a frame or a form is its [head](blocks.md#the-head). The other keys of an `out=` block
are the action's [outputs](spot-toml.md#actionsid), each by its name, and a list repeats its key:

```text
out=
path=/tmp/a.png
tag=red
tag=work
```

The caller gets this block, through `openspot run` or `env.<binding>.<action>()`. A view that asks people something,
such as a picker, ends its call with `spot.send`, and the action's next run answers `out=`.

### Forms

`form=<action>`, such as `form=rename`, asks people for that action's inputs. Its fields are the inputs, and Return
calls the action. [Ask for details in a form](../act/forms.md) shows one.

## What each word gets

Openspot sends a word's inputs on stdin, then your settings as `setting.<name>=` lines.
[Words Openspot calls](spot-toml.md#words-openspot-calls) says when each word comes and its mode.

An input you declare comes as `input.<name>=`. Each input Openspot adds comes under `input.openspot.`, such as
`input.openspot.query=`. Don't name an input `openspot`.

| Word                 | Inputs                                                                                 |
| -------------------- | -------------------------------------------------------------------------------------- |
| `show`               | `openspot.event`, the event that ran it; `openspot.route`, the sheet, empty for the first; see [Inputs of show](#inputs-of-show). |
| `search`             | `openspot.query`, the text; `openspot.alt`, once for each query people may have meant, such as in another keyboard layout. |
| `openspot.sheet.text` | `openspot.value`, the text; `openspot.alt`.                                           |
| `openspot.sheet.more` | `openspot.after`, the id of the last item; `openspot.value`, the search text. Print the next items, or nothing at the end. |
| `press`              | `openspot.item`, the id of the selected block of any kind, and `openspot.item.data.<key>` for each `data.*` key of an item. |
| `drag`               | `openspot.item`, once for each item.                                                   |
| `command`            | `openspot.name`, the word; `openspot.text`, the rest of the line.                      |
| `schedule`           | `openspot.cron`, the line; `openspot.late`, the seconds since it was due.              |
| `<action>`           | Its inputs; `openspot.item` from a selected block; `openspot.value`, the new value, from a field; `openspot.dry-run=true` only in a [dry-run](spot-toml.md#dry-run). |
| `openspot.setting.change` | `openspot.name`, the setting.                                                          |
| `openspot.app.front`, `openspot.app.update` | `openspot.value`, the app's bundle ID, or the new version.        |
| `openspot.access.change` | `openspot.value`, the permission, such as `screen`.                                    |
| `openspot.power.change` | `openspot.value`: `ac`, `battery` or `ups`.                                            |
| `openspot.disk.mount`, `openspot.device.connect` | `openspot.value`, its path or its name.                       |
| `openspot.system.load` | `openspot.cpu` and `openspot.memory`, each a percent.                                  |
| Any other word or event | none                                                                                |
| `<binding>.<event>`  | The event's values, as the sender declares them in [`[events]`](spot-toml.md#eventsname). |

### Inputs of show

- `openspot.event` is `openspot.panel.open`, `openspot.sheet.open`, `openspot.spot.want` or `openspot.spot.change`.
- `openspot.value` is the bundle ID of the front app, on `openspot.panel.open`.
- `openspot.query`, on `openspot.sheet.open`, is the text the opener typed in the sheet's field, such as with
  `openspot spot open <id> --query <text>`.

Files that people drop, pick or hand on with Tab come to an action's input of type `[file]`; see
[How it takes it](../connect/attachments.md#how-it-takes-it).

## How a run ends

A run fails when it prints `error=`, exits with a code other than 0, or is a `show` that prints nothing but writes to
stderr. People see the `error` message, or else the last line on stderr. A `show` that writes nothing at all shows
Nothing here yet. The Timeline keeps each failure with the whole run, under `spot:<id>` and `tag:failure`. The caller of
an action gets the exit codes of [How a command ends](commands.md#how-a-command-ends).

By default, `show` has 10 seconds to print its first block, or Openspot stops it. Each other run has 60 seconds. A run
that waits on people, such as a form, has no limit.

A program that your script starts reads the script's stdin. To stop that, close it with `</dev/null`, as in
`curl "$url" </dev/null`.

## The link

File descriptor 11 is the link to Openspot. Each `openspot` command your program starts takes it, so Openspot knows
which spot and which run asks. When a language closes it in the programs it starts, as Swift's `Process` does, the
command finds your spot by the token in `OPENSPOT_LINK`.

Openspot knows the caller by the link, not by the variables of the process:

- Each process your spot starts inherits the link, so leave fd 11 open. From Swift, start a process with `posix_spawn`,
  since Foundation's `Process` closes it.
- An app your spot opens doesn't get the link. The link ends with your spot's process.
- A process that closed fd 11 is still known by the process group Openspot started it in, but it can't use
  `openspot run` or `openspot emit`.
- A call that runs in a process of its own, such as one the running app hands back, has only the rights of your spot's
  process.

| Variable          | Is                                                                 |
| ----------------- | ------------------------------------------------------------------ |
| `OPENSPOT_ID`     | The id of your spot.                                               |
| `OPENSPOT_DATA`   | The folder where your spot keeps what lasts.                       |
| `OPENSPOT_SH`     | The path of the shell helper.                                      |
| `OPENSPOT_LINK`   | A token of the link.                                               |
| `OPENSPOT_STAYS`  | `1` when your program stays, with `stay = true`.                   |
| `PATH`            | The folder of the `openspot` command, then the `PATH` Openspot started with, then `/opt/homebrew/bin` and `/usr/local/bin`, then `/usr/bin`, `/bin`, `/usr/sbin` and `/sbin`. Your login shell's paths aren't on it. |
| `LC_ALL`          | `en_US.UTF-8`.                                                     |

## Stay framing

A spot with [`stay = true`](spot-toml.md#keys) runs once and gets each word on stdin as one block: `call=` with a
number, `arg=` with the word, then its inputs and settings, and a blank line.

```text
call=7
arg=openspot.system.load
input.openspot.cpu=12
input.openspot.memory=40
```

The program answers in frames, each ended by `---`. A frame `call=7` starts the answer to that call, and each frame
after it belongs to the call until a frame `end=7`:

```text
call=7
---
frame=
title=CPU 12%
---
end=7
---
```

`---` ends a frame. Openspot draws it, and the call goes on. `end=<n>` ends the call. Its last frame is its answer, and
the caller stops waiting. A frame outside a call, such as a new list after `end=7`, shows at once. A block `stop=7` on
stdin asks the program to stop that call. When Openspot closes stdin, end the program and each program it started.
[Without the helper](../further/staying.md#without-the-helper) shows a spot that prints these lines.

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
| `openspot_serve <function> "$@"`             | Runs the function for each word; see [Keep your spot running](../further/staying.md). |

## Versions

This is protocol `1`. A spot may say so with `protocol = 1` in `spot.toml`; a spot without the key is protocol 1.

A minor version, such as 1.1, only adds: a word Openspot calls, a command, a use, a kind of block, a class or a key. A
word never changes what it means, and a cut word is never used again. A change that breaks a spot would be protocol 2.

Three rules let the protocol hold still:

1. Each word of Openspot with a dot starts with [`openspot.`](spot-toml.md#reserved-words), such as
   `openspot.sheet.more`, and each new kind of block has a dot, such as `chart.line`. The words of 1.0 without one, such
   as `show` and `press`, keep their names. A spot's own ids and views never have a dot.
2. Each name has one owner. A spot's keys on an item live under `data.`: `data.path=` comes back as
   `input.openspot.item.data.path`. Each input Openspot adds lives under `input.openspot.`. Openspot never names a key
   `data.*`, and a spot never names an input `openspot`.
3. A list repeats its key, once per value. A value holds no commas, tabs or `k=v` pairs.

Protocol 1.0 freezes only what the reference specifies: this page (the word in argv, the lines on stdin, the process
link and the exit codes), the [lines of a frame](#lines), the [nine kinds of block and their keys](blocks.md), the
[types](spot-toml.md#types), `spot.toml`, the [words Openspot calls](spot-toml.md#words-openspot-calls), these three
rules, and the [stay framing](#stay-framing). The commands and the Swift API of a view only grow, and never change a
word, but are not frozen whole. The commands for tests, such as `panel press`, `panel key` and `panel type`, are not
part of the protocol and may change.

The time limits, the pause in typing, each size limit and the size of a peek are defaults, not protocol, and may change
in any version.

An older Openspot can meet words of a newer minor version, and a newer one can meet mistakes. `openspot check` fails on
each word it doesn't know. When Openspot loads or reads such a word:

- It skips an unknown key in `spot.toml` or in a frame, and logs it once, so a spot for 1.2 runs on 1.0.
- It draws an unknown kind of block as the block's title and detail.
- It refuses a spot with an unknown use.
- It refuses a spot whose `protocol` has a newer major version, and says "Update Openspot".
