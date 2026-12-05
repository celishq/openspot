# The openspot command

Openspot's commands are its own actions. Your spot calls one with `openspot <noun> <verb>`, and it works the same in
a terminal. A command that needs a [use](spot-toml.md#uses) runs only for a spot that lists the use. These are the
commands a spot uses most; [the openspot commands](../../app/Help/commands.md) lists every one, and
`openspot help <noun>` prints the verbs of one noun. The commands grow by adding, and never change a word; see
[Versions](../../PROTOCOL.md#versions).

```text
                    uses                                [bindings]
   Openspot  <------------------  your spot  ------------------>  another spot
   commands    openspot <noun> <verb>        openspot run <binding>.<action>
                                             openspot emit <event>
```

A spot reaches only what it declared: Openspot's commands through its uses, and another spot through a binding.

## How a command ends

| Exit code | Means                                                                       |
| --------- | --------------------------------------------------------------------------- |
| `0`       | It's done.                                                                  |
| `1`       | It failed. The message is on stderr.                                        |
| `2`       | `openspot` doesn't take its words, such as an unknown verb or a wrong input. |
| `3`       | It needs Openspot, and Openspot didn't answer.                              |
| `4`       | People closed what it showed, such as the view of `openspot run`.          |

A command that changes the Mac, waits for people or opens a window fails in a read; see
[Words Openspot calls](spot-toml.md#words-openspot-calls) and [the commands that fail in a read](../../app/Help/commands.md#the-commands-that-fail-in-a-read).

## Build and try a spot

| Command                                             | Does                                                                     |
| --------------------------------------------------- | ------------------------------------------------------------------------ |
| `openspot spot new <name> --from <kind>`            | Writes a spot that works, from `button`, `list`, `number` or `form`.     |
| `openspot spot run <id> [word] [<name>=<value>...]` | Runs one word of a spot as Openspot does, and prints what it printed. With `--dry-run`, it runs an action as a [dry-run](spot-toml.md#dry-run). |
| `openspot spot log <id>`                            | Prints the last runs of a spot, with their stdin, stdout, stderr and exit code. |
| `spot build <id>`                                   | Runs the spot's [`build`](spot-toml.md#the-program) when a file of its folder is newer than its program. Run it after each change. |
| `openspot check spots [--json] [folder]`            | Runs each `build` that is due, loads and runs each spot of a folder once, and prints a `fault` block for each mistake. |
| `openspot playground open [<page>]`                 | Opens the Playground, where you change a frame of each block and see what it draws. |
| `openspot spot actions [id]`                        | Prints each action of a spot and each command of its uses, with their inputs and outputs. |
| `openspot schema`                                   | Prints the JSON Schema of `spot.toml`.                                   |
| `openspot types [id]`                               | Writes `openspot.d.ts` beside a `.js` spot, or `Openspot.swift` beside a `.swift` spot. |

## While your spot runs

| Command                                             | Does                                                                     |
| --------------------------------------------------- | ------------------------------------------------------------------------ |
| `notify [--id <id>] [--level <level>] [--work] [--action <name>] [--detail <words>] [--icon <icon>] <title>...` | Sends a notification, even when the panel is closed. With no words, it draws the frame on stdin. [A notification](#a-notification) has the rest. It works in `show`. |
| `notify --remove <id>`                              | Takes your notification with the id away.                                |
| `openspot select <item>`                            | Selects a row of your sheet once your next frame shows.                  |
| `openspot attachment add [--id <id>] [--for <time>] <kind>=<value>... [title=<words>] [app=<app>] [icon=<icon>]` | Puts a value in the panel's field as a chip of its own: `file=` once for each file, `url=` or `text=`. A later add with the same `--id` replaces the chip. `--for` keeps the chip that long, also across opens of the panel; with none, it lasts until the panel closes. `icon=` takes what [`icon`](spot-toml.md#keys) in spot.toml takes. On stdin, blocks after the value draw its [details](../connect/attachments.md#give-a-value). It works in `show` and `attachment.pick`, and needs `attachment` in `uses`. |
| `openspot attachment add clipboard [--within <age>]` | Puts what the clipboard holds in the panel's field: its files, a link, a text or an image, and nothing for a password or a one-time code. The chip keeps the first million characters of a longer text, and the spot that takes it gets the whole text, read when people hand it on. An image is saved to a file only then. When your spot's timeline holds the copy before it, from within the same age, that copy shows as a second chip. With `--within`, it adds only a copy that Openspot first saw within the age, as `clipboard read` takes it. It needs `attachment` and `clipboard` in `uses`. |
| `openspot route push <route> [--title <words>] [--replace]` | Shows a page of your spot over the sheet.                        |
| `openspot route back [--root]`                      | Goes back one page, or to the first.                                     |
| `openspot route close`                              | Takes each sheet of your spot off.                                       |
| `openspot setting get <key>`                        | Prints a setting, such as a `secret`, which never comes on stdin.        |
| `openspot setting set <key> [value]`                | Keeps a setting, or removes it with no value.                            |
| `openspot file open <path>... [--reveal]`         | Opens each file in its app, or with `--reveal` shows them selected in Finder. A relative path is in the spot's data folder, or, typed in a terminal, in its folder. |
| `openspot file read <path>`                        | Prints the text of a file. A relative path, such as `Wishes.md`, is in the spot's data folder, and `~/` is the home folder. |
| `openspot file write <path>`                       | Writes stdin as the whole file. A relative path is in the spot's data folder, which it makes; any other folder must be there already. Outside the data folder and temp folders, it needs the folder in [`files`](spot-toml.md#keys). From JavaScript, `openspot.call(["file", "write", path], text)` gives it the text. |
| `openspot file remove <path> [--force]`            | Moves a file to the Trash, or with `--force` deletes it for good. A relative path is in the spot's data folder. Outside the data folder and temp folders, it needs the folder in `files`. It removes no folder. |
| `openspot folder pick`                              | Prints the folder people pick, or nothing after Cancel.                  |
| `openspot timer add <time> <action> [<name>=<value>...]` | Runs an action of your spot at an ISO 8601 time, or `someday`, and prints the timer's id. It needs `timer` in `uses`. |
| `openspot timer list`                               | Prints an item for each timer of your spot.                              |
| `openspot timer remove <id>`                        | Removes a timer.                                                         |
| `openspot timeline add [<key>=<value>...]`          | Adds an entry to your spot's timeline and prints its id: `text=`, `url=` or `file=` once for each file, with `title=`, `detail=`, `app=`, `icon=`, `key=`, `at=` and `tag=` once for each tag. With none, it takes the same lines on stdin. It needs `timeline` in `uses`, and works in a show. |
| `openspot timeline get <id>` | Prints the whole value of the entry: its text, its link, or the path of each file on a line. |
| `openspot timeline list [--spot <id>] [--all] [--about <id>] [--within <age>] [--search <words>] [--order newest\|oldest] [--after <id>] [--limit <n>] [--fold <age>] [--parts <hours>]` | Prints an item for each entry of your spot's timeline, newest first, or in the time order of `--order`. Each item holds the entry's `kind`. `--spot` and `--all` read other timelines and need `read`. `--about <id>` stands for the word `spot:<id>`. A session carries the tag `session`, and lists only under `is:session`, `tag:session` or `spot:openspot`. `--fold`, when the words only pick a spot or a kind, prints the entries of the age, then the older ones in a group for each part of today, such as `2026-11-26-morning`, each day before it this week, and each week before that: a block `group=<span>` with its `size`, `at`, `count`, `sessions`, a `spot=<id>:<count>` line for each spot and its three most common `icon=` lines, followed by its newest 8 entries. `--parts 5,12,17` sets the hours at which the morning, the afternoon and the evening start, for the groups and for `on:`. |
| `openspot timeline forget <id>`                     | Takes an entry out of the timeline.                                      |
| `openspot session open <id>`                        | Opens again the session of a timeline entry, as it was: its pages, the page it showed and its text. It asks the spot again and runs no action. |
| `openspot session back [<steps>]`, `forward [<steps>]` | Goes to the session before or after, as `⇧⌘[` and `⇧⌘]` do, and past the newest one to the panel. |
| `openspot panel open`, `close`                      | Opens the panel, as its key does, or closes it. |
| `openspot panel type <text> [--pace <ms>] [--clear]` | Types the text into the field one character at a time, `--pace` milliseconds apart (80 by default), after the text the field holds, or in place of it with `--clear`. |
| `openspot panel key <key>...`                       | Presses each key as the keyboard does, such as `return`, `escape`, `tab`, `up`, `down`, `cmd+k` or `shift+cmd+[`. |
| `openspot panel press <part>`                       | Presses a part of the open sheet by its id, such as a button. |
| `openspot panel state [--json]`                     | Prints what the panel shows: `open=`, `text=`, `sheet=`, `route=`, `selected=`, `menu=`, `chips=` and `moving=`. |
| `openspot panel wait <key>=<value>... [--within <age>]` | Waits until `panel state` shows each fact, for 10 s or the age of `--within`, and fails with the first fact it missed. Each other `panel` call returns once its change is applied, so a script needs no pause between them. |
| `openspot timeline restore <id>`                    | Brings back an entry forgotten in the last 10 minutes.                   |
| `openspot timeline tag <id> <tag>`, `untag <id> <tag>` | Adds a tag to an entry, or takes it away. Keep for never removes an entry tagged `pinned`. Openspot sets `failure` and `session` itself, so they fail with exit code 2. |
| `openspot timeline keep <days>`, `pause <age>`, `resume` | Sets how many days every timeline keeps, adds nothing for the age, or ends the pause. Only you and Openspot's own spots can. |
| `openspot cache get <name>`                         | Prints the value your spot keeps as `<name>`, and runs its filler when it is missing or old. |
| `openspot cache age <name>`                         | Prints the seconds since your spot kept `<name>`, or nothing.            |
| `openspot cache set <name>`                         | Keeps stdin as `<name>`, and asks your spot again for the panel's search. |
| `openspot spot open <id>`                           | Opens the panel on a spot, or its window. |
| `openspot front app`, `openspot browser tab <app>`, `openspot browser tabs <app>` or `openspot selection read <app>` | Prints what people work on, or nothing. It needs `read` in `uses`, and fails in `show` when Openspot may not read it yet. |
| `openspot browser open <url> [--app <app>]`, `openspot browser close <app> [--url <url>]` | Opens a page, or closes the front tab of a browser while it shows the page. It needs `browser` in `uses`. |
| `openspot clipboard read [--within <age>]` | Prints the text on the clipboard. With `--within`, it prints it only when Openspot first saw that copy within the age: seconds, or a number with `s`, `m`, `h` or `d`, such as `2m`. |
| `openspot clipboard read --blocks [--within <age>]` | Prints the copy in its kind, as `openspot timeline add` takes it: `text=`, `url=`, or `file=` once for each file, with an image saved to a file, and `app=` and `icon=` of the app in front when Openspot saw the copy. It prints nothing for a password, a one-time code or a text over 25 MB. |
| `openspot date read [--morning h:mm] <words>...`    | Prints the date the words name, such as `25 dec`, `2h`, `251226`, `next christmas` or `the weekend`, as `item`, `time` and `at`, the moment in ISO 8601, at the morning for a day with no time, or nothing when they are more than a date. |

The `panel type`, `panel key` and `panel press` commands are for tests. They are not part of the protocol, and may
change.

In each command, an app is its bundle ID, such as `com.apple.Safari`. Each list a command prints is blocks, as your script prints them, or JSON with `--json` where the command takes it.

## Talk to another spot

A spot talks to another in two ways, and only two. Each needs the other spot in your `[bindings]`.

```text
   action: a call that waits                     event: news that waits for nothing

   your spot --- run picker.pick ---> snooze     your spot --- emit saved ---+--> a spot
             <------ out.when= ------                        (goes on)     +--> a spot
   one spot answers; you get outputs,                                      +--> (or none)
   a failure, or exit code 4                     you never learn who heard it
```

| Command                                             | Does                                                                     |
| --------------------------------------------------- | ------------------------------------------------------------------------ |
| `openspot run <binding>.<action> [<name>=<value>...] [--out <name>] [--stdin <name>]` | Runs an action of a spot you bind, waits, and prints its outputs. It may ask people, with a form or a view; exit code 4 says they closed it. |
| `openspot emit <event> [<name>=<value>...]`         | Sends one of your spot's [events](spot-toml.md#eventsname) with its values, and returns at once. Each spot that binds yours and lists `<binding>.<event>` in `[on]` hears it. |

The called spot declares the action in [`[actions.<id>]`](spot-toml.md#actionsid). The sender declares the event in
`[events.<name>]`, with the type of each value:

```text
# the sender, notes.spot
[events.saved]
path = "file"

openspot emit saved path=/Users/me/Notes/today.md

# a listener
[bindings]
notes = { spot = "notes" }

[on]
"notes.saved" = true
```

The listener runs with the word `notes.saved` and `input.path`. A reaction may act; see
[Words Openspot calls](spot-toml.md#words-openspot-calls). In JavaScript, `env.picker.pick()` runs the action and `env.emit("saved", { path })` sends the event.

## A notification

One key, `--level`, says how much a notification needs people. Openspot decides when they see it.

| Level            | Means                      | Outside Focus                                      | During Focus                                  |
| ---------------- | -------------------------- | -------------------------------------------------- | --------------------------------------------- |
| `quiet`          | Done; nobody needs to look. | The timeline only.                                | The timeline only.                            |
| `info`, the default | Good to know.           | A notification.                                    | Held, then one grouped notification when Focus ends or the panel opens. |
| `needs-you`      | People must act.           | A notification that stays, a mark on the card, and a count in the menu bar. | Held, and first in line when the panel opens. |
| `now`            | It can't wait.             | A notification that stays.                         | Shows, even in Focus. It needs the use `interrupt`. |

Focus means macOS Focus, a screen share or full screen. A spot sends 6 `info` notifications an hour by default; after them, the
rest go to `quiet`, and one line says how many Openspot held, such as "Held 4 from Mail". People can set the highest
level your spot may use, in its Settings. A notification about a card people can see doesn't show. `level` on the head
of a frame is the same key for a state that lasts, and it clears when the next frame drops it.

By default, up to twenty notifications wait in line, and an `info` notification leaves 5 seconds after it shows. The
newest shows, and the next steps in when it leaves. While the pointer is on it, it stays, and its time starts again when the pointer
leaves. A click on a notification closes it.

A notification is words, or a frame on stdin, with the same lines as `show` prints:

```text
openspot notify Saved.
openspot notify --id upload --action open-uploads --detail "Click to see them." Uploading 3 files.
openspot notify --id upload --icon tray Uploaded 2 of 3 files.
openspot notify --level needs-you --action review "Two files couldn't upload."
openspot notify --id backup < backup.frame
openspot notify --remove upload
```

| Option             | Is                                                                                    |
| ------------------ | ------------------------------------------------------------------------------------- |
| `--id <id>`        | Its id. A later notification of your spot with the same id changes it in place.       |
| `--level <level>`  | `quiet`, `info`, `needs-you` or `now`, as the table above says. `info` by default.    |
| `--work`           | Work that runs: a spinner in place of the icon, and no time limit. It stays until `--remove` or your spot's next notification. |
| `--action <name>`  | The action of your spot that a click runs. With none, a click opens your spot.        |
| `--detail <words>` | A second, quieter line under the title.                                               |
| `--icon <icon>`    | The icon before the words: an SF Symbol, an emoji or an image file of your spot's folder. With none, your spot's icon shows. |

Options come before the words, which are the title. With no `--detail`, the first sentence is the title and the rest
the detail. A failure shows a warning sign in place of your spot's icon.

A frame draws its blocks in place of the words, and may use your spot's own [views](../further/views.md). Its head
takes `title`, `detail`, `icon`, `class` and `level`, as any frame's head, and an option wins over its key. The whole
notification is one click, so a button in it does nothing. A `notification:` class shows a part only in a notification,
as `card:` does on a card. `backup.frame` above holds a ring and a line of words:

```ini
frame=
class=flex-row items-center gap-2
title=Backup at 72%

number=done
value=72
max=100
unit=%
type=ring

text=words
title=Backup
detail=72% of 40 GB
```

In JavaScript, `env.notify()` takes words or blocks: `env.notify("Uploading 3 files.", { id: "upload", action:
"open-uploads", level: "info" })` takes the same options, and an array of blocks, as a function returns them, draws a
frame.

## Write a message

A notification or a failure line tells people what happened and what to do next. Say what still worked, and the step that
fixes the rest, in one or two calm sentences. Put each key in backticks. The title says what happened, and the detail
adds one fact or the next step.

A failure line of an attachment source shows under the field in three short lines at most, so keep it under 90
characters. Openspot cuts a longer one.

- Instead of `Oops! Something went wrong.`, write `Openspot cannot find a screenshot.`
- Instead of `Error 1: osascript failed.`, write ``Copied, but Openspot cannot paste. Press `⌘V`, or allow Openspot in
  Accessibility.``
