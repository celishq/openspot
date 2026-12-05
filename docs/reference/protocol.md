# The protocol

Openspot runs your program with a word, sends its inputs on stdin, and reads the lines it prints. This page is that
exchange, line by line. [Blocks](blocks.md) says what each block of a frame draws.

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

## Lines

How Openspot reads what you print.

| Rule                 | Is                                                                                  |
| -------------------- | ----------------------------------------------------------------------------------- |
| `key=value`          | One line. It splits at the first `=`.                                               |
| The first key        | The kind of the block, and its id, such as `item=4120`.                             |
| `parent=<id>`        | Puts the block inside the block with that id.                                       |
| A blank line         | Ends a block.                                                                       |
| `\n` and `\\`        | A new line and a backslash inside a value. `esc` of the shell helper writes them.  |
| An empty value       | No value.                                                                           |
| The same key again   | One more value of a list, such as each `keywords=` of a row.                        |
| `---`                | Ends a frame. Openspot draws each frame as it comes.                                |

A list repeats its key, once for each value. A value never holds a list: no commas, tabs or `k=v` inside it.

The first frame replaces what shows, and so does a later one that starts with `frame=`. A later frame without it
changes only the blocks it prints: a known id changes only the keys it prints, and a new id joins the end.

A value that comes from data, such as a file name, must not add a line. Print it with `esc` or `openspot_kv` of the
[shell helper](#the-shell-helper), or make sure it holds no new line.

## The answer

The first block of an answer says what the answer is. It starts with one of four keys, and an answer is exactly one of
them:

| Key      | The answer is                                                                         |
| -------- | ------------------------------------------------------------------------------------- |
| `frame`  | Blocks to draw. Its value is the route of the page the frame is for, empty for the first sheet. |
| `form`   | A form that asks the person for the inputs of an action. Its value is the action, such as `form=rename`: its fields are that action's inputs, and Return calls it. It takes the place of `frame`. |
| `out`    | The outputs of an action, as data. It draws nothing. |
| `error`  | A failure, with its message, which people see. `link=<url>` names a page that helps them fix it. |

The rest of the first block of a frame or a form is its [head](blocks.md#the-head). The other keys of an `out=` block
are the action's [outputs](spot-toml.md#actionsid), each by its name, and a list repeats its key:

```text
out=
path=/tmp/a.png
tag=red
tag=work
```

The caller of the action, through the `run` command or `env.<binding>.<action>()`, gets this block. A view that asks
the person, such as a picker, ends its call with `spot.send`, and the action's next run answers `out=`.

## What each word gets

Openspot runs your program with a word, such as `ports.sh press`. It sends the word's inputs on stdin, then your
settings as `setting.<name>=` lines. [Words Openspot calls](spot-toml.md#words-openspot-calls) says when each word
comes and its mode.

An input you declare comes as `input.<name>=`. Each input that Openspot adds comes under `input.openspot.`, such as
`input.openspot.query=`. You never name an input `openspot`, and Openspot names no other, as with `data.` on a row.

| Word                 | Inputs                                                                                 |
| -------------------- | -------------------------------------------------------------------------------------- |
| `show`               | `openspot.event`: `openspot.panel.open`, `openspot.sheet.open`, `openspot.spot.want` or `openspot.spot.change`; `openspot.value`, the bundle ID of the front app on `openspot.panel.open`; `openspot.route`, the page, empty for the first; `openspot.query`, on `openspot.sheet.open`, the text that the opener typed in the sheet's field, such as `openspot spot open <id> --query <text>`. |
| `search`             | `openspot.query`, the text; `openspot.alt`, once for each query people may have meant, such as in another keyboard layout. Print rows, or nothing. |
| `every`              | none                                                                                   |
| `openspot.sheet.text` | `openspot.value`, the text; `openspot.alt`.                                           |
| `openspot.sheet.more` | `openspot.after`, the id of the last row; `openspot.value`, the search text. Print the next rows, or nothing at the end. |
| `openspot.cache.<name>` | none                                                                                |
| `openspot.attachment.pick` | none                                                                             |
| `press`              | `openspot.item`, the id of the selected block of any kind, and `openspot.item.data.<key>` for each `data.*` key of an item. |
| `drag`               | `openspot.item`, once for each row.                                                    |
| `command`            | `openspot.name`, the word; `openspot.text`, the rest of the line.                      |
| `schedule`           | `openspot.cron`, the line; `openspot.late`, the seconds since it was due.              |
| `<action>`           | Its inputs. From a selected block, `openspot.item`; from a field, `openspot.value`, its new value; in a dry-run, `openspot.dry-run=true`, which comes only then. Files that people drop, pick or hand on with Tab come to an input of type `[file]`; see [the actions of spot.toml](spot-toml.md#actionsid). |
| `openspot.setting.change` | `openspot.name`, the setting.                                                          |
| `openspot.app.front` | `openspot.value`, its bundle ID.                                                       |
| `openspot.app.update` | `openspot.value`, its version.                                                         |
| `openspot.access.change` | `openspot.value`, the access, such as `screen`.                                        |
| `openspot.system.load` | `openspot.cpu` and `openspot.memory`, each a percent.                                  |
| `openspot.power.change` | `openspot.value`: `ac`, `battery` or `ups`.                                            |
| `openspot.disk.mount` | `openspot.value`, its path.                                                            |
| `openspot.device.connect` | `openspot.value`, its name.                                                            |
| Another event of Openspot | none                                                                              |
| `<binding>.<event>`  | The event's values, as the sender declares them in [`[events]`](spot-toml.md#eventsname). |

## How a run ends

A run fails when it prints `error=`, exits with a code other than 0, or is a `show` that prints nothing but writes to
stderr. People see the `error` message, or else the last line your program wrote to stderr. When `show` prints nothing
and writes nothing to stderr, the sheet says Nothing here yet. The Timeline keeps each failure with the whole run, under
`spot:<id>` and `tag:failure`. The caller of an action gets the exit codes of
[How a command ends](commands.md#how-a-command-ends).

Every run has a time limit. By default, `show` has 10 seconds to print its first block, or Openspot stops it, and each
other run has 60 seconds. A run that waits on the person, such as a form, has no limit.

A program your script starts reads the script's stdin. Close it with `</dev/null`, as in `curl "$url" </dev/null`.

## The link

Descriptor 11 is the link to Openspot. Each `openspot` command that your program starts takes it, so Openspot knows
which spot and which run asks. Some languages close descriptor 11 in the programs they start, such as Swift's
`Process`. Then the command finds your spot by the token in `OPENSPOT_LINK`.

| Variable          | Is                                                                 |
| ----------------- | ------------------------------------------------------------------ |
| `OPENSPOT_ID`     | The id of your spot.                                               |
| `OPENSPOT_DATA`   | The folder where your spot keeps what lasts.                       |
| `OPENSPOT_SH`     | The path of the shell helper.                                      |
| `OPENSPOT_LINK`   | A token of the link, for a language whose process tools close descriptor 11. |
| `OPENSPOT_STAYS`  | `1` when Openspot keeps your program running, as `stay = true` asks. |
| `PATH`            | The folder of the `openspot` command, then the `PATH` Openspot started with, then `/opt/homebrew/bin` and `/usr/local/bin`, then `/usr/bin`, `/bin`, `/usr/sbin` and `/sbin`. Your login shell's paths aren't on it. |
| `LC_ALL`          | `en_US.UTF-8`.                                                     |

## Stay framing

A spot with [`stay = true`](spot-toml.md#keys) runs once and gets each word on stdin. Each word comes as one block:
`call=` with a number, `arg=` with the word, then its inputs and settings, and a blank line.

```text
call=7
arg=openspot.system.load
input.openspot.cpu=12
input.openspot.memory=40
```

The program answers in frames, each ended by `---`. A frame that starts with `call=7` belongs to that call, and so does
each frame after it until `end=7`. A frame `end=7` ends the call:

```text
call=7
---
frame=
title=CPU 12%
---
end=7
---
```

`---` ends a frame: Openspot draws it, and the call goes on, so the program may print more frames for it. `end=<n>`
ends the call: its last frame is its answer, and the caller stops waiting. A frame outside a call, such as a new list
after `end=7`, shows at once. A block `stop=7` on stdin asks the program to stop that call. When Openspot closes stdin,
end the program, with each program it started.
[Without the helper](../further/staying.md#without-the-helper) shows a spot that prints these lines.

## The shell helper

`. "$OPENSPOT_SH"` reads stdin once and gives these functions. Once it's loaded, read stdin only with `value` or
`openspot_input`.

| Function                                     | Does                                                                          |
| -------------------------------------------- | ----------------------------------------------------------------------------- |
| `value <name>`                               | Prints each value of an input, such as `value openspot.item.data.path`, or of a line, such as `value setting.city`. |
| `openspot_input`                             | Prints stdin as it came.                                                      |
| `openspot_has <name>`                        | Succeeds when stdin holds the input or the line, even empty, as each field of a form comes. |
| `esc <text>`                                 | Prints words as one value, with `\n` and `\\`.                                 |
| `openspot_kv <key> <value>`                  | Prints one line, with its value escaped.                                      |
| `openspot_item <id> <title> [detail] [icon]` | Prints a blank line, then one `item` block.                                   |
| `openspot_items [kind]`                      | Prints a block for each line of stdin: id, title, detail and icon, split by tabs. |
| `openspot_value <key> <text>`                | Prints each value of a key in a text, such as what a command printed.         |
| `openspot_rows <key>...`                     | Prints a line of tab-separated values for each block of stdin.                |
| `openspot_keep <file> [text]`                | Writes the text, or stdin, to the file whole, so a stop never leaves half of it. |
| `openspot_toggle <file> <line>`              | Adds the line to the file when the file lacks it, and takes it out when it holds it. |
| `openspot_foot <act> <title> <leave> <title> [wait]` | Prints the big buttons at the foot of a sheet: the act on `⌘⏎`, when its title is given, then a button that leaves. |
| `openspot_paste <text>`                      | Pastes the text into the front app. It needs `paste` in `[uses]`.               |
| `openspot_serve <function> "$@"`             | Runs the function for each word; see [Keep your spot running](../further/staying.md). |
