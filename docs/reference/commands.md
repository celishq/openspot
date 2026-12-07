# The openspot command

Your spot calls Openspot with the `openspot` command, as Terminal does, such as `openspot notify Saved.` This page lists
the commands a spot calls most. [The openspot commands](../../app/Help/commands.md) lists every one, and
`openspot help <noun>` prints a noun's verbs.

A command that needs a [use](spot-toml.md#uses) runs only for a spot that lists it. An app is named by its bundle ID,
such as `com.apple.Safari`. A list prints as blocks, or as JSON with `--json`. Commands only grow; see
[Versions](protocol.md#versions).

## How a command ends

| Exit code | Means                                                                                        |
| --------- | -------------------------------------------------------------------------------------------- |
| `0`       | Done. An action's outputs are on stdout.                                                     |
| `1`       | Failed, such as an action that answered `error=`. The message is on stderr.                  |
| `2`       | Words it doesn't take: an unknown verb, binding or action, or an input of the wrong type.    |
| `3`       | Openspot didn't answer.                                                                      |
| `4`       | People closed what it showed, such as an action's form. It's not a failure.              |

A command that changes the Mac, waits for people or opens a window fails in a [read](spot-toml.md#words-openspot-calls);
see [the list](../../app/Help/commands.md#the-commands-that-fail-in-a-read).

## The sheet

| Command | Does |
| ------- | ---- |
| `openspot route push <route> [--title <words>] [--replace] [--query <text>]` | Pushes another sheet of your spot over the sheet. `--query` types the text in its field. |
| `openspot route back [--root]`                      | Goes back one sheet, or to the first.                                    |
| `openspot route close`                              | Takes each sheet of your spot off.                                       |
| `openspot select <item>`                            | Selects an item of your sheet once your next frame shows.                |
| `openspot spot open <id>`                           | Opens the panel on a spot, or its window.                                |
| `openspot notify [--id <id>] [--work] [--action <name>] [--detail <words>] [--icon <icon>] <title>...` | Shows a [notification](#a-notification) of the words, or of the frame on stdin. Works in a read. |
| `openspot notify --remove <id>`                     | Takes your notification with the id away.                                |

### A notification

A notification shows your spot's words even when the panel is closed. It doesn't show for a card people can see. By
default, up to 20 wait in line, and the newest shows. Each leaves 5 seconds after it shows. While the pointer is over
it, it stays, and its time starts again when the pointer leaves. A click closes it.

To show one, give `openspot notify` its words, or a frame on stdin:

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

Put the flags before the words, which are the title. With no `--detail`, the first sentence is the title and the rest is
the detail. A failure shows a warning sign in place of your spot's icon.

With no words, it draws the frame on stdin, as `show` prints it, and may use your spot's [views](../further/views.md).
Its head takes `title`, `detail`, `icon` and `class`, and a flag wins over its key. A button in it does nothing, because
a click on the notification is one act. A `notification:` class applies only there. Here's `backup.frame` from above:

```ini
frame=
title=Backup at 72%

number=done
value=72
max=100
variant=ring
```

## What your spot keeps

A relative path is in the spot's data folder, which `file write` creates. `~/` is the home folder. Typed in Terminal,
`file open` takes a relative path in the spot's folder. Outside the data folder and the temp folders, `file write` and
`file remove` need the folder in [`files`](spot-toml.md#keys). The timeline commands need `timeline`;
[the timeline guide](../../app/Help/timeline.md) has every flag and search word.

| Command | Does |
| ------- | ---- |
| `openspot setting get <key>`                        | Prints a setting, such as a `secret`, which never comes on stdin.        |
| `openspot setting set <key> [value]`                | Keeps a setting, or removes it with no value.                            |
| `openspot file open <path>... [--reveal]`           | Opens each file in its app, or with `--reveal` shows them in Finder.     |
| `openspot file read <path>`                         | Prints the text of a file.                                               |
| `openspot file write <path>`                        | Writes stdin as the whole file, in a folder that is there already. From JavaScript, `openspot.call(["file", "write", path], text)`. |
| `openspot file remove <path> [--force]`             | Moves a file to the Trash, or with `--force` deletes it. It removes no folder. |
| `openspot folder pick`                              | Prints the folder people pick, or nothing after Cancel.             |
| `openspot cache get <name>`                         | Prints the value your spot keeps as `<name>`, and runs its filler when it's missing or old. |
| `openspot cache age <name>`                         | Prints the seconds since your spot kept `<name>`, or nothing.            |
| `openspot cache set <name>`                         | Keeps stdin as `<name>`, and asks your spot again for the panel's search. |
| `openspot timer add <time> <action> [<name>=<value>...]` | Runs an action of your spot at an ISO 8601 time, or `someday`, and prints the timer's id. Needs `timer`. |
| `openspot timer list`, `timer remove <id>`          | Prints an item for each timer of your spot, or removes one.              |
| `openspot timeline add [<key>=<value>...]`          | Adds an [entry](../remember/timeline.md) to your spot's timeline and prints its id. Works in a read. |
| `openspot timeline get <id>`                        | Prints the whole value of an entry: its text, its link, or a line for each file. |
| `openspot timeline list [flags]`                    | Prints an item for each entry of your spot's timeline, newest first.     |
| `openspot timeline forget <id>`, `restore <id>`     | Takes an entry out, or brings it back within 10 minutes.                 |
| `openspot timeline tag <id> <tag>`, `untag <id> <tag>` | Adds a tag to an entry, or takes it away. `failure` and `session` are Openspot's, and fail with exit code 2. |

## What people work on

| Command | Does |
| ------- | ---- |
| `openspot front app`, `browser tab <app>`, `browser tabs <app>`, `selection read <app>` | Prints what people work on, or nothing. Needs `context`, and fails in `show` while Openspot may not read it yet. |
| `openspot browser open <url> [--app <app>]`, `browser close <app> [--url <url>]` | Opens a page, or closes a browser's front tab while it shows the page. Needs `browser`. |
| `openspot attachment add [--id <id>] [--for <time>] <kind>=<value>... [title=<words>] [app=<app>] [icon=<icon>]` | Puts a value in the panel's field as an [attachment](../connect/attachments.md#give-a-value). Works in `show` and `openspot.attachment.pick`. Needs `attachment`. |
| `openspot attachment add clipboard [--within <age>]` | Puts the [clipboard](#the-clipboard) in the field as an attachment. Needs `attachment` and `clipboard`. |
| `openspot clipboard copy [file] [--text <words>]`  | Copies the file as Finder does, the words of `--text`, or stdin. Needs `clipboard`. |
| `openspot clipboard read [--within <age>]`          | Prints the text on the clipboard.                                        |
| `openspot clipboard read --blocks [--within <age>]` | Prints the copy as `timeline add` takes it: `text=`, `url=` or `file=` once for each file, with `app=` and `icon=`. |
| `openspot date read [--morning h:mm] <words>...`    | Prints the date the words name, such as `25 dec`, `2h`, `251226` or `the weekend`, as `item`, `time` and `at` in ISO 8601, at the morning for a day with no time, or nothing when the words are more than a date. |

### The clipboard

- `--within` takes only a copy that Openspot first saw within the age, such as `90`, `2m`, `1h` or `1d`.
- `--blocks` saves an image to a file, and `app=` and `icon=` name the app in front at the copy. It prints nothing for a
  password, a one-time code or a text over 25 MB.
- `attachment add clipboard` adds nothing for a password or a one-time code. Its attachment keeps the first million characters
  of a text, and the spot that takes it gets the whole text, read at the hand-on, when an image is saved to a file too.
  When your spot's timeline holds the copy before it, within the same age, that copy shows as a second attachment.

## Talk to another spot

Each needs the other spot in your `[bindings]`, as [Talk to other spots](../connect/other-spots.md) shows.

| Command                                             | Does                                                                     |
| --------------------------------------------------- | ------------------------------------------------------------------------ |
| `openspot run <binding>.<action> [<name>=<value>...] [--out <name>] [--stdin <name>]` | Runs an action of a spot you bind, waits, and prints its [`out=` block](protocol.md#the-answer). |
| `openspot emit <event> [<name>=<value>...]`         | Sends one of your spot's [events](spot-toml.md#eventsname) and returns at once. |

## Write a message

A notification or a failure line says what happened and what to do next, in one or two calm sentences. Say what still
worked, and the step that fixes the rest. Put each key in backticks. The title says what happened, and the detail adds
one fact or the next step. A failure line of an attachment source shows in three short lines at most. Keep it under 90
characters, since Openspot cuts a longer one.

- Instead of `Oops! Something went wrong.`, write `Openspot cannot find a screenshot.`
- Instead of `Error 1: osascript failed.`, write
  ``Copied, but Openspot cannot paste. Press `⌘V`, or allow Openspot in Accessibility.``
