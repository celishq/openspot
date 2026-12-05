# The openspot command

Openspot's commands are its own actions. Your spot calls one with `openspot <noun> <verb>`, and it works the same in a
terminal. A command that needs a [use](spot-toml.md#uses) runs only for a spot that lists it. This page lists the
commands a spot uses most. [The openspot commands](../../app/Help/commands.md) lists every one, and `openspot help <noun>`
prints the verbs of a noun. The commands grow by adding; see [Versions](../../SPOTS.md#versions).

An app is its bundle ID, such as `com.apple.Safari`. A list prints as blocks, or as JSON with `--json` where it's taken.

## How a command ends

| Exit code | Means                                                                                        |
| --------- | -------------------------------------------------------------------------------------------- |
| `0`       | Done. An action's outputs are on stdout.                                                     |
| `1`       | It failed, such as an action that answered `error=`. The message is on stderr.               |
| `2`       | Words it doesn't take: an unknown verb, binding or action, or an input of the wrong type.    |
| `3`       | Openspot didn't answer.                                                                      |
| `4`       | The person closed what it showed, such as an action's form or view. It's not a failure.     |

A command that changes the Mac, waits for the person or opens a window fails in a read; see
[Words Openspot calls](spot-toml.md#words-openspot-calls) and
[the commands that fail in a read](../../app/Help/commands.md#the-commands-that-fail-in-a-read).

## Build and try a spot

| Command                                             | Does                                                                     |
| --------------------------------------------------- | ------------------------------------------------------------------------ |
| `openspot spot new <name> --from <kind>`            | Writes a spot that works, from `button`, `list`, `number` or `form`.     |
| `openspot spot run <id> [word] [--dry-run] [<name>=<value>...]` | Runs one word of a spot as Openspot does, and prints what it printed. `--dry-run` runs an action as a [dry-run](spot-toml.md#dry-run). |
| `openspot spot log <id>`                            | Prints the last runs of a spot, with stdin, stdout, stderr and exit code. |
| `openspot spot build <id>`                          | Runs the spot's [`build`](spot-toml.md#the-program) when a file of its folder is newer than its program. |
| `openspot check spots [--json] [folder]`            | Runs each due `build`, loads and runs each spot of a folder once, and prints a `fault` for each mistake. |
| `openspot playground open [<page>]`                 | Opens the Playground, where you change a frame of each block.            |
| `openspot spot actions [id]`                        | Prints each action of a spot and each command of its uses, with inputs and outputs. |
| `openspot schema`                                   | Prints the JSON Schema of `spot.toml`.                                   |
| `openspot types [id]`                               | Writes `openspot.d.ts` beside a `.js` spot, and `Openspot.swift` beside the views of a spot. |

## The sheet

| Command | Does |
| ------- | ---- |
| `openspot route push <route> [--title <words>] [--replace] [--query <text>]` | Shows a page of your spot over the sheet. `--query` types the text in the field of the new page. |
| `openspot route back [--root]`                      | Goes back one page, or to the first.                                     |
| `openspot route close`                              | Takes each sheet of your spot off.                                       |
| `openspot select <item>`                            | Selects a row of your sheet once your next frame shows.                  |
| `openspot spot open <id>`                           | Opens the panel on a spot, or its window.                                |

## Notifications

| Command | Does |
| ------- | ---- |
| `openspot notify [--id <id>] [--work] [--action <name>] [--detail <words>] [--icon <icon>] <title>...` | Shows a [notification](#a-notification) of the words, or of the frame on stdin. It works in a read. |
| `openspot notify --remove <id>`                     | Takes your notification with the id away.                                |

### A notification

A notification shows even when the panel is closed, but not about a card the person can see. By default, up to twenty
wait in line, the newest shows, and each leaves 5 seconds after it shows. The pointer on it holds it, and its time starts
again when the pointer leaves. A click closes it.

```sh
openspot notify Saved.
openspot notify --id upload --action open-uploads --detail "Click to see them." Uploading 3 files.
openspot notify --id backup < backup.frame
openspot notify --remove upload
```

| Flag               | Is                                                                                    |
| ------------------ | ------------------------------------------------------------------------------------- |
| `--id <id>`        | Its id. A later notification of your spot with the same id changes it in place.       |
| `--work`           | A spinner in place of the icon, and no time limit, until `--remove` or your spot's next notification. |
| `--action <name>`  | The action of your spot that a click runs, in place of opening your spot.             |
| `--detail <words>` | A second, quieter line.                                                               |
| `--icon <icon>`    | An SF Symbol, an emoji or an image file of your spot, in place of your spot's icon.   |

Flags come before the words, which are the title. With no `--detail`, the first sentence is the title and the rest the
detail. A failure shows a warning sign in place of your spot's icon.

With no words, it draws the frame on stdin, as `show` prints it, with your spot's [views](../further/views.md) too. Its
head takes `title`, `detail`, `icon` and `class`, and a flag wins over its key. A button in it does nothing, since the
whole notification is one click. A `notification:` class applies only there. `backup.frame` above:

```ini
frame=
class=flex-row items-center gap-2
title=Backup at 72%

number=done
value=72
max=100
unit=%
variant=ring

text=words
value=72% of 40 GB
```

In JavaScript, `env.notify("Uploading 3 files.", { id: "upload", action: "open-uploads" })` takes the same flags, and
the array of blocks that a handler returns draws a frame.

## Attachments

| Command | Does |
| ------- | ---- |
| `openspot attachment add [--id <id>] [--for <time>] <kind>=<value>... [title=<words>] [app=<app>] [icon=<icon>]` | Puts a value in the panel's field as a chip; see [Give a value](../connect/attachments.md#give-a-value). It works in `show` and `openspot.attachment.pick`, and needs `attachment`. |
| `openspot attachment add clipboard [--within <age>]` | Puts what the clipboard holds in the panel's field as a chip; see [the clipboard](#the-clipboard). It needs `attachment` and `clipboard`. |

## Settings

| Command | Does |
| ------- | ---- |
| `openspot setting get <key>`                        | Prints a setting, such as a `secret`, which never comes on stdin.        |
| `openspot setting set <key> [value]`                | Keeps a setting, or removes it with no value.                            |

## Files and folders

A relative path is in the spot's data folder, which `file write` makes, and `~/` is the home folder. Typed in a terminal,
`file open` takes a relative path in the spot's folder. Outside the data folder and the temp folders, `file write` and
`file remove` need the folder in [`files`](spot-toml.md#keys).

| Command | Does |
| ------- | ---- |
| `openspot file open <path>... [--reveal]`          | Opens each file in its app, or with `--reveal` shows them selected in Finder. |
| `openspot file read <path>`                        | Prints the text of a file.                                               |
| `openspot file write <path>`                       | Writes stdin as the whole file, into a folder that is there already. In JavaScript, `openspot.call(["file", "write", path], text)`. |
| `openspot file remove <path> [--force]`            | Moves a file to the Trash, or with `--force` deletes it for good. It removes no folder. |
| `openspot folder pick`                             | Prints the folder the person picks, or nothing after Cancel.             |

## Timers

| Command | Does |
| ------- | ---- |
| `openspot timer add <time> <action> [<name>=<value>...]` | Runs an action of your spot at an ISO 8601 time, or `someday`, and prints the timer's id. Needs `timer`. |
| `openspot timer list`                               | Prints an item for each timer of your spot.                              |
| `openspot timer remove <id>`                        | Removes a timer.                                                         |

## Timeline

These need `timeline` in `[uses]`. [The timeline guide](../../app/Help/timeline.md) has every flag and search word.

| Command | Does |
| ------- | ---- |
| `openspot timeline add [<key>=<value>...]`          | Adds an entry to your spot's timeline and prints its id; see [Keep a timeline](../remember/timeline.md). It works in a read. |
| `openspot timeline get <id>`                        | Prints the whole value of an entry: its text, its link, or a line for each file. |
| `openspot timeline list [flags]`                    | Prints an item for each entry of your spot's timeline, newest first. |
| `openspot timeline forget <id>`                     | Takes an entry out of the timeline.                                      |
| `openspot timeline restore <id>`                    | Brings back an entry forgotten in the last 10 minutes.                   |
| `openspot timeline tag <id> <tag>`, `untag <id> <tag>` | Adds a tag to an entry, or takes it away. Openspot sets `failure` and `session` itself, so they fail with exit code 2. |

## Cache

| Command | Does |
| ------- | ---- |
| `openspot cache get <name>`                         | Prints the value your spot keeps as `<name>`, and runs its filler when it's missing or old. |
| `openspot cache age <name>`                         | Prints the seconds since your spot kept `<name>`, or nothing.            |
| `openspot cache set <name>`                         | Keeps stdin as `<name>`, and asks your spot again for the panel's search. |

## What people work on

| Command | Does |
| ------- | ---- |
| `openspot front app`, `browser tab <app>`, `browser tabs <app>`, `selection read <app>` | Prints what the person works on, or nothing. Needs `context`, and fails in `show` while Openspot may not read it yet. |
| `openspot browser open <url> [--app <app>]`, `browser close <app> [--url <url>]` | Opens a page, or closes a browser's front tab while it shows the page. Needs `browser`. |

## The clipboard

| Command | Does |
| ------- | ---- |
| `openspot clipboard read [--within <age>]`          | Prints the text on the clipboard.                                        |
| `openspot clipboard read --blocks [--within <age>]` | Prints the copy as `openspot timeline add` takes it: `text=`, `url=` or `file=` once for each file, with `app=` and `icon=`. |

- `--within` takes only a copy that Openspot first saw within the age: seconds, or a number with `s`, `m`, `h` or `d`,
  such as `2m`.
- `--blocks` saves an image to a file. `app=` and `icon=` name the app in front when Openspot saw the copy. It prints
  nothing for a password, a one-time code or a text over 25 MB.
- `attachment add clipboard` adds files, a link, words or an image, and nothing for a password or a one-time code. Its
  chip keeps the first million characters of a text, and the spot that takes it gets the whole text, read when the
  person hands it on. An image is saved to a file only then. When your spot's timeline holds the copy before it, from
  within the same age, that copy shows as a second chip.

## Dates

| Command | Does |
| ------- | ---- |
| `openspot date read [--morning h:mm] <words>...`    | Prints the date the words name, such as `25 dec`, `2h`, `251226`, `next christmas` or `the weekend`, as `item`, `time` and `at` in ISO 8601, or nothing when they are more than a date. A day with no time takes the morning. |

## Talk to another spot

Each needs the other spot in your `[bindings]`; [Talk to other spots](../connect/other-spots.md) shows both.

| Command                                             | Does                                                                     |
| --------------------------------------------------- | ------------------------------------------------------------------------ |
| `openspot run <binding>.<action> [<name>=<value>...] [--out <name>] [--stdin <name>]` | Runs an action of a spot you bind, waits, and prints its [`out=` block](protocol.md#the-answer). |
| `openspot emit <event> [<name>=<value>...]`         | Sends one of your spot's [events](spot-toml.md#eventsname) and returns at once. |

In JavaScript, `env.<binding>.<action>()` runs the action and `env.emit(event, values)` sends the event.

## Write a message

A notification or a failure line tells the person what happened and what to do next. Say what still worked, and the
step that fixes the rest, in one or two calm sentences. Put each key in backticks. The title says what happened, and the
detail adds one fact or the next step.

A failure line of an attachment source shows under the field in three short lines at most, so keep it under 90
characters. Openspot cuts a longer one.

- Instead of `Oops! Something went wrong.`, write `Openspot cannot find a screenshot.`
- Instead of `Error 1: osascript failed.`, write ``Copied, but Openspot cannot paste. Press `⌘V`, or allow Openspot in
  Accessibility.``
