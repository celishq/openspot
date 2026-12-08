# The openspot command

Your spot calls Openspot with the `openspot` command, as Terminal does. `openspot help <noun>` prints a noun's verbs.

A spot's program calls Openspot like this:

```sh
openspot setting get token
openspot cache get line
openspot timer add 2026-11-24T09:25:00+01:00 remind words="Stand-up in 5 minutes"
openspot notify Saved.
```

The commands come in these parts:

| Part                                          | Holds                                                   |
| --------------------------------------------- | ------------------------------------------------------- |
| [How a command ends](#how-a-command-ends)     | The exit codes.                                         |
| [The sheet](#the-sheet)                       | The commands that change what your spot shows.          |
| [A notification](#a-notification)             | `notify` and its flags.                                 |
| [What your spot keeps](#what-your-spot-keeps) | Settings, files, caches, timers and the timeline.       |
| [What people work on](#what-people-work-on)   | The front app, the browser, attachments and the clipboard. |
| [Talk to another spot](#talk-to-another-spot) | `run` and `emit`.                                       |
| [The Mac](#the-mac)                           | Permissions, calendars, reminders, the screen and windows. |
| [The panel](#the-panel)                       | The panel, its search and its sessions.                 |
| [Spots and the Store](#spots-and-the-store)   | Add, sign and review spots, and the stores.             |
| [Build and check](#build-and-check)           | The guide, checks, pictures and prompts.                |
| [Openspot](#openspot)                         | The app, its updates, themes and account.               |
| [Write a message](#write-a-message)           | The words of a notification or a failure line.         |

Each command follows [the rules of every call](../../app/Help/commands.md#how-a-call-ends), and these:

- A command that needs a [use](spot-toml.md#uses) runs only for a spot that lists it.
- A command that fails in a [read](protocol.md#the-words) says so; see
  [The commands that fail in a read](../../app/Help/commands.md#the-commands-that-fail-in-a-read).
- A command that only you can run fails for a spot, and works in Terminal.
- A command whose entry names no use, such as `notify` or `folder pick`, needs none.

## How a command ends

[How a call ends](../../app/Help/commands.md#how-a-call-ends) gives each exit code.

## The sheet

### route push

`openspot route push <route> [--title <words>] [--replace] [--query <text>]`

Pushes another sheet of your spot over the sheet. Fails in a read.

- `<route>` can be any name.
- `--replace` takes the place of the sheet that shows.
- `--query` types the text in its field.

### route back

`openspot route back [--root]`

Goes back one sheet, or with `--root` to the first. Fails in a read.

### route close

`openspot route close`

Takes each sheet of your spot off, back to the sheet that opened it or to the panel. Fails in a read.

### select

`openspot select <item>`

Selects an item of your sheet once your next frame shows. Works in a read.

### spot open

`openspot spot open <id> [--select] [--query <text>]`

Opens the panel on a spot, as a new flow, or its window. Fails in a read.

- `--select` only selects its card on the panel.
- `--query` types the text in the field of its sheet, and `show` gets it as `input.openspot.query`.
- An `openspot.spot.install` handler opens nothing while a sheet or a form shows.

### spot push

`openspot spot push <id> [page] [--replace] [--title <words>]`

Pushes a spot, or a sheet of it, over the flow that shows, or opens the panel on it when no sheet shows. Fails in a
read.

### spot pop

`openspot spot pop <id> [--all]`

Goes back one sheet of a spot that shows, or with `--all` to its first sheet. Fails in a read.

## A notification

A notification shows your spot's words even when the panel is closed.

```sh
openspot notify Saved.
openspot notify --id upload --action open-uploads --detail "Click to see them." Uploading 3 files.
openspot notify --id backup < backup.frame
openspot notify --remove upload
```

- It doesn't show for a card people can see.
- By default, up to 20 wait in line, and the newest shows.
- Each leaves 5 seconds after it shows.
- While the pointer is over it, it stays, and its time starts again when the pointer leaves.
- A click closes it.

### notify

`openspot notify [--id <id>] [--work] [--action <name>] [--detail <words>] [--icon <icon>] <title>...`

Shows a notification of the words, or of the frame on stdin. Works in a read.

| Flag               | Is                                                                                    |
| ------------------ | ------------------------------------------------------------------------------------- |
| `--id <id>`        | Its id. A later notification of your spot with the same id changes it in place.       |
| `--work`           | A spinner in place of the icon, and no time limit.                                    |
| `--action <name>`  | The action of your spot that a click runs, in place of opening your spot.             |
| `--detail <words>` | A second, quieter line.                                                               |
| `--icon <icon>`    | An SF Symbol, an emoji or an image file of your spot, in place of your spot's icon.   |

- Put the flags before the words, which are the title.
- With no `--detail`, the first sentence is the title and the rest is the detail.
- `--work` lasts until `--remove` or your spot's next notification.
- A failure shows a warning sign in place of your spot's icon.

### notify with a frame

With no words, `notify` draws the frame on stdin, as `show` prints it. Here's `backup.frame` from above:

```ini
frame=
title=Backup at 72%

number=done
value=72
max=100
variant=ring
```

- It may use your spot's [views](../further/views.md).
- Its head takes `title`, `detail`, `icon` and `class`, and a flag wins over its key.
- A button in it does nothing, because a click on the notification is one act.
- A `notification:` class applies only there.

### notify --remove

`openspot notify --remove <id>`

Takes your notification with the id away.

## What your spot keeps

### Paths

- A relative path is in the spot's data folder, which `file write` creates.
- `~/` is the home folder.
- Typed in Terminal, `file open` takes a relative path in the spot's folder.
- Outside the data folder and the temp folders, `file write` and `file remove` need the folder in
  [`files`](spot-toml.md#files).

### setting get

`openspot setting get [--spot <id>] <key>`

Prints a setting, such as a `secret`, which never comes on stdin, or nothing.

- A secret prints as `•••`, except to a run of its own spot.
- `--spot` reads another spot's setting, which needs `spots`.

### setting set

`openspot setting set [--spot <id>] <key> [value]`

Keeps a setting, or removes it with no value.

- `openspot help setting` lists the keys that Openspot keeps for people, such as `menubar` and `window`, and those of
  the spot `openspot`.
- A key that Openspot keeps for people fails in a read.
- `--spot` changes another spot's setting, which needs `spots`.
- A spot can't set [`files`](spot-toml.md#files). Only you change it, under Folders it writes to in the spot's
  Settings, or in Terminal.

### setting list

`openspot setting list [--spot <id>] [--json]`

Prints a record for each row of Settings, of the app and of each spot, or of one spot, `openspot` for the app. Needs
`spots`.

- Each record has `item=`, `spot=`, `name=` (the spot's name), `key=` (what `setting set` takes), `title=`, `value=`
  (`set` for a secret), `kind=`, `section=`, `icon=` and `detail=`.
- A choice also has its `options=` and `default=`.

### setting change

`openspot setting change [--spot <id>] <key>`

Runs the action of the setting in the panel, which can ask with a form. Fails in a read.

- A `text` setting with the name of one of the spot's `[actions]` shows Choose… on its row, in place of a text field.
  Choose… runs this change, and its form opens as a sheet of the Settings window.
- A form whose one field is a choice sends each tick at once, and Done closes it.

### setting remove

`openspot setting remove [--spot <id>] <key>`

Removes a value, a secret too. Only you can run it, in Settings or in Terminal.

### file open

`openspot file open <path>... [--reveal]`

Opens each file in its app, or with `--reveal` shows them in Finder. Fails in a read.

### file read

`openspot file read <path>`

Prints the text of a file.

### file write

`openspot file write <path>`

Writes stdin as the whole file, in a folder that is there already. Fails in a read.

- From JavaScript, call `openspot.call(["file", "write", path], text)`.

### file remove

`openspot file remove <path> [--force]`

Moves a file to the Trash, or with `--force` deletes it. Fails in a read.

- It removes no folder.

### folder pick

`openspot folder pick`

Prints the folder people pick, or nothing after Cancel. Fails in a read.

### cache get

`openspot cache get <name>`

Prints the value your spot keeps as `<name>`, and runs its filler when it's missing or old.

- The filler is the word `openspot.cache.<name>`, which runs in the background, one run at a time.
- Nothing runs on a clock, so a cache that no one reads never fills.

### cache age

`openspot cache age <name>`

Prints the seconds since your spot kept `<name>`, or nothing.

### cache set

`openspot cache set <name>`

Keeps stdin as `<name>`. When the value changed, Openspot asks your spot again for the panel's search, and shows its
open sheet again.

- A spot keeps 16 MB at most.
- The cache lives in Openspot's caches folder and lasts through a restart. Openspot may drop it from memory when the
  Mac runs low, and macOS may clear the folder.

### timer add

`openspot timer add <time> <action> [<name>=<value>...]`

Runs an action of your spot at an ISO 8601 time, or `someday`, and prints the timer's id. Needs `timer`.

- [Run once, at a time](../react/on-a-schedule.md#run-once-at-a-time) shows it at work.

### timer list

`openspot timer list`

Prints an item for each timer of your spot: its id, its action as the title, its time in `at`, and each input as
`input.<name>`. Needs `timer`.

### timer remove

`openspot timer remove <id>`

Removes a timer of your spot. Needs `timer`.

### timeline add

`openspot timeline add [<key>=<value>...]`

Adds an [entry](../remember/timeline.md) to your spot's timeline and prints its id. Needs `timeline`. Works in a read.

- An entry holds one value: `text=`, `url=`, or `file=` once for each file. The command takes it as words or as lines
  on stdin, and adds nothing without one.
- `title=`, `detail=` and `icon=` draw the entry, and `app=` names the bundle ID of the app it came from.
- `key=` names the entry. An add with the same key moves that entry to the top with the new value.
- `tag=` adds a tag, once for each tag.
- `at=` sets a past time in ISO 8601. Without it, the entry takes the time of the add.
- A [peek](../show/peek.md) on stdin after the value is kept with the entry, with a copy of each picture;
  [Who may call](spot-toml.md#who-may-call) says which buttons it keeps. By default, a peek over 8 KB fails, and the
  entry is kept without it.

### timeline get

`openspot timeline get <id>`

Prints the whole value of an entry: its text, its link, or a line for each file. Needs `timeline`.

### timeline list

`openspot timeline list [flags]`

Prints an item for each entry of your spot's timeline, newest first. Needs `timeline`.

- Each item holds its `kind` and its kept peek.
- While a spot that read a timeline has its sheet open, another spot's add to that timeline runs its `show` again.
- [The timeline guide](../../app/Help/timeline.md) has every flag and search word.

### timeline forget

`openspot timeline forget <id>`

Takes an entry out. Needs `timeline`.

### timeline restore

`openspot timeline restore <id>`

Brings back an entry that `timeline forget` took out, within 10 minutes. Needs `timeline`.

### timeline tag

`openspot timeline tag <id> <tag>`

Adds a tag to an entry, such as `pinned`, which Keep for never removes. Needs `timeline`.

- `failure` and `session` are Openspot's, and fail with exit code 2.

### timeline untag

`openspot timeline untag <id> <tag>`

Takes a tag away from an entry. Needs `timeline`.

### timeline keep

`openspot timeline keep <days>`

Keeps each entry for the days, 30 by default, and drops what is older. Only you can run it.

### timeline pause

`openspot timeline pause <age>`

Adds nothing to any timeline for the age, such as `1h`. Only you can run it.

### timeline resume

`openspot timeline resume`

Ends a pause of the timeline. Only you can run it.

## What people work on

### front app

`openspot front app`

Prints the `app=` bundle ID, `name=` and `path=` of the app in front of Openspot, or nothing. Needs `context`.

- It fails in `show` while Openspot may not read it yet. So do `browser tab`, `browser tabs` and `selection read`.

### browser tab

`openspot browser tab <app>`

Prints the `url=`, `title=` and `app=` of the front tab of the browser, or nothing when it is not running. Needs
`context`.

### browser tabs

`openspot browser tabs <app>`

Prints a record for each tab of each window of the browser. Needs `context`.

- Each has `url=`, `title=`, `window=` (1 is the front window), `index=`, `active=` and `app=`.

### browser page

`openspot browser page <url> [--html]`

Prints the `url=`, `title=` and `app=` of the open tab that shows the page, in any browser, or with `--html` the HTML
of its page. It prints nothing when no tab shows it.

### selection read

`openspot selection read <app>`

Prints what is selected in the app, and its `app=`: a `file=` for each file selected in Finder, or the `text=`
selected in another app. Needs `context`.

- It prints nothing when the app is not running or has no selection.

### browser open

`openspot browser open <url> [--app <app>]`

Opens a page in the browser, or in the default browser. Needs `browser`.

### browser close

`openspot browser close <app> [--url <url>]`

Closes the front tab of the browser's front window, with `--url` only while it shows the page, and prints
`closed=true` or `false`. Needs `browser`.

### attachment add

`openspot attachment add [--id <id>] [--for <time>] <kind>=<value>... [title=<words>] [app=<app>] [icon=<icon>]`

Puts a value in the panel's field as an [attachment](../connect/a-source.md#give-a-value). Needs `attachment`.

- It works in `show` and `openspot.attachment.pick`.
- `file=`, `url=` or `text=` is the value. Give `file=` once for each file; several make one attachment.
- `title=` is the words under the field. `app=` is the app whose icon the attachment shows. `icon=` is as
  [`icon`](spot-toml.md#icon) in `spot.toml`.
- With no arguments, it reads the same lines on stdin, as `browser tab` prints them. No value there adds nothing.
- Blocks on stdin after the value are what the attachment holds, drawn under the field in two lines with the
  [`attachments:`](classes.md#prefixes) prefix. Only `text`, `number` and `picture` blocks may follow a first block of
  frame keys, such as `class`. Another kind fails with exit code 2.
- `--id` names the attachment, so a later add with that id replaces it. Without it, the id comes from the value, so the
  same value stays one attachment.
- `--for`, such as `90` or `2m`, keeps it that long, across opens, even while the panel shows. With none, it lasts until
  the panel closes. Files gives each new file the rest of its 2 minutes.
- The attachment shows the value's `icon=`. Without one, it shows the spot's `icon` when that's an image file, then the
  icon of the app in front when the value comes from it, then the spot's symbol.
- An attachment shows only when some spot has an item for it, and a source runs only when some spot has an item for
  some kind.
- While a source runs `openspot.attachment.pick`, or `show` on `openspot.panel.open`, the field says
  `Reading <app>…`. When it adds nothing, the field says `Nothing to attach from <app>`.
- When the run fails, or gives no answer in 3 seconds by default, the field says why. While the field is empty, the
  first item is the fix: the `link=` of its `error=` or of a failed `openspot` command, such as Allow Automation, or
  else Open Settings at the source's page. The next Tab reads again.
- A source stays off the panel and out of search, unless `"openspot.sheet.open"` or `"openspot.sheet.text"` in
  `[on]` gives it a sheet.
- People hide a source's attachment in its Settings, or with `openspot setting set --spot <id> attachment false`;
  `true` shows it again. A hidden source runs nothing when the panel opens, and its spot stays on.

### attachment add clipboard

`openspot attachment add clipboard [--within <age>]`

Puts the [clipboard](#the-clipboard) in the field as an attachment. Needs `attachment` and `clipboard`.

### clipboard copy

`openspot clipboard copy [file] [--text <words>]`

Copies the file as Finder does, the words of `--text`, or stdin. Needs `clipboard`. Fails in a read.

### clipboard paste

`openspot clipboard paste [file] [--text <words>]`

Pastes the clipboard into the front app, or into the app that was in front when Openspot showed. Needs `paste`. Fails
in a read.

- It never pastes into Openspot.
- With a file or `--text`, it pastes that instead, marked so that no clipboard history keeps it, then puts back what
  the clipboard held.

### clipboard read

`openspot clipboard read [--within <age>] [--blocks]`

Prints the text on the clipboard. Needs `clipboard`.

- `--blocks` prints the copy as `timeline add` takes it: `text=`, `url=` or `file=` once for each file, with `app=`
  and `icon=`.

### date read

`openspot date read [--morning h:mm] [--evening h:mm] [--later hours] [--weekend saturday|sunday] [words...]`

Prints the date the words name, such as `25 dec`, `2h`, `251226`, `later`, `the weekend`, `3 days ago` or
`morgen 15:00`, as `item`, `time` and `at` in ISO 8601.

- `item` is `yyyy-MM-dd`, with `HH:mm` in the zone of the Mac when the words name a time.
- A day with no time comes at the morning.
- Six or eight digits are a date in the order of the region.
- `--morning` (8:00) and `--evening` (19:00) set those times, `--later` (3) the hours that `later` waits, and
  `--weekend` (saturday) the day the weekend starts.
- With no words, it reads each line of stdin and prints a block for each, with `words=`.
- It prints nothing when the words are more than a date.

### The clipboard

- `--within` takes only a copy that Openspot first saw within the age, such as `90`, `2m`, `1h` or `1d`.
- `--blocks` saves an image to a file, and `app=` and `icon=` name the app in front at the copy.
- `--blocks` prints nothing for a password, a one-time code or a text over 25 MB.
- `attachment add clipboard` adds nothing for a password or a one-time code.
- Its attachment keeps the first million characters of a text. The spot that takes it gets the whole text, read at the
  hand-on, when an image is saved to a file too.
- When your spot's timeline holds the copy before it, within the same age, that copy shows as a second attachment.

## Talk to another spot

Each command here needs the other spot in your `[bindings]`; see [Talk to other spots](../connect/other-spots.md).

### run

`openspot run <binding>.<action> [<name>=<value>...] [--out <name>] [--stdin <name>]`

Runs an action of a spot you bind, waits, and prints its [`out=` block](protocol.md#the-answer).

- `--out <name>` prints only that output, one value a line.
- It works in a read, but the action it runs can't show a view there.
- When the action answers with a view, the view shows over your sheet. Until the run ends, each call of that view has
  your spot's id in `input.openspot.for`.

### emit

`openspot emit <event> [<name>=<value>...]`

Sends one of your spot's [events](spot-toml.md#eventsname) and returns at once.

- [Tell other spots what happened](../connect/other-spots.md#tell-other-spots-what-happened) shows it at work.

## The Mac

### access list

`openspot access list`

Prints an `item=<id>` record for each macOS permission that a spot can need, then `app=`, `path=` and `access=` for
each app that Openspot reads. Needs `context`.

- The permissions are `accessibility`, `automation`, `screen`, `calendars`, `reminders`, `camera`, `microphone`,
  `input` and `helper`.
- Each has its `title=`, its `access=`, the `spots=` that are on and need it for a call they make, and as `maybe=` the
  spots that need it only for some forms of a call.
- A permission is `allowed`, `denied`, `unasked`, or `unknown`, as for an app that is closed.
- The record of the selected text has `app=accessibility`.

### access ask

`openspot access ask <app|accessibility>`

Asks macOS for Openspot's permission for the app, or to Accessibility, when people have not chosen yet, and prints its
record. Needs `context`. Fails in a read.

### access grant

`openspot access grant [id] [--next] [--end]`

Opens the ask in the panel, which walks people through each macOS permission that a spot lacks, one at a time. Needs
`spots`.

- With a permission, such as `screen`, it walks them through that one.
- `--next` takes the step the ask waits on: it asks macOS, which shows its own question or its switch in System
  Settings, or restarts Openspot for a step that needs it.
- With no id, it prints the guided grant that runs, or nothing when none runs. `--end` ends it.
- That print is an `item=grant` block with `spot=`, `title=`, the `ask=` that says what the spot would like to do, the
  `step=` it waits on and the `allow=` words of its main button.
- Then it prints an `item=<access>` block for each step, with `title=`, the `icon=` and `color=` it has in Settings,
  `state=` (`done`, `now` or `next`), the `place=` of its switch in System Settings, `how=`, the line that says where
  to turn it on when it turns on only there, and `why=` the spot needs it.

### calendar events

`openspot calendar events [--days n] [--all] [--hide id]...`

Prints each event that has not ended through the end of day n as a row. Needs `calendar`.

- [The calendar guide](../../app/Help/calendar.md) has each flag and the fields of a row.

### calendar calendars

`openspot calendar calendars`

Prints each calendar as a row. Needs `calendar`.

### calendar add

`openspot calendar add [--dry-run] <words>...`

Adds an event from words such as `Lunch tomorrow 13:00`, and prints its row. Needs `calendar`. Fails in a read.

- With `--dry-run`, it prints the row, adds nothing and works in a read.

### calendar show

`openspot calendar show <id>`

Opens Calendar on the day of the event of a row. Needs `calendar`. Fails in a read.

### reminders due

`openspot reminders due [--days n] [--hide id]...`

Prints each open reminder that is late or due through the end of day n, and each one done today, as a row. Needs
`reminders`.

### reminders lists

`openspot reminders lists`

Prints each list of reminders as a row. Needs `reminders`.

### reminders in

`openspot reminders in <list>`

Prints each open reminder of a list, named by its id or its title, as a row. Needs `reminders`.

### reminders add

`openspot reminders add [--dry-run] [--url link] [--notes text] [--at time] [--list list] [--no-alert] <words>...`

Adds a reminder from words such as `Call mom tomorrow 9am`, and prints its row. Needs `reminders`. Fails in a read.

- With `--dry-run`, it prints the row, adds nothing and works in a read.

### reminders move

`openspot reminders move <id> [--dry-run] [--no-alert] <words>...`

Moves a reminder to the time of words such as `in 1 hour`, and prints its row. Needs `reminders`. Fails in a read.

### reminders done

`openspot reminders done <id> [true|false]`

Ticks a reminder, or with `false` opens it again. Needs `reminders`. Fails in a read.

### reminders remove

`openspot reminders remove <id>`

Deletes a reminder. Needs `reminders`. Fails in a read.

### reminders show

`openspot reminders show [<id>]`

Opens Reminders on the reminder of a row, or on its lists with no id. Needs `reminders`. Fails in a read.

### screen sources

`openspot screen sources`

Prints each display, window, microphone and camera as a row, with its source as the id. Needs `screen`.

- [The screen guide](../../app/Help/screen.md) has each source, input and flag of `screen`.

### screen shot

`openspot screen shot [source] [--cursor] [file]`

Takes a picture and prints its path. Needs `screen`. Fails in a read.

### screen record start

`openspot screen record start [source] [input]... [--cursor] [--events file] [file]`

Starts a recording to `.mp4` or `.mov`. Needs `screen`. Fails in a read.

### screen record stop

`openspot screen record stop`

Ends the recording and prints each file, the video first. Needs `screen`. Fails in a read.

### screen record status

`openspot screen record status`

Prints `state=recording` with its files and seconds, or `state=idle`. Needs `screen`.

### window frame

`openspot window frame`

Prints the front window, then the usable area of its screen, as `x y width height` from the top left of the main
screen. Needs `windows`.

### window move

`openspot window move frame...`

Moves the front window to a frame, `x y width height`. Needs `windows`. Fails in a read.

- `50%`, `1/2` or a number from 0 to 1 is a part of the area, and any other number is points.
- With more frames, it moves to the frame after the one it holds now.

### color pick

`openspot color pick`

Prints the colour people pick on the screen. Needs `color`. Fails in a read.

### power lid-closed

`openspot power lid-closed`

Keeps the Mac awake with its lid closed while the call runs, and prints `on` once it holds. Needs `power`. Fails in a
read.

- The screen can still sleep and lock.

### power readings

`openspot power readings [--json]`

Prints one sample of the power of the chip as one block: `watts`, `cpu-watts`, `gpu-watts`, `ane-watts` and
`thermal-pressure`.

### emoji list

`openspot emoji list [--tone name]`

Prints each emoji as an item, with its name in the language of the Mac.

- An emoji that takes a skin tone has `tones=`, its forms in each tone from none to dark, split by spaces.

### symbols list

`openspot symbols list`

Prints each symbol of the Character Viewer as an item.

### translate text

`openspot translate text [--from code] [--to code]`

Translates the text on stdin.

- It prints `status=unknown` when it can't tell the language of the text, `status=missing` when macOS hasn't
  downloaded a language, `status=unsupported` when it knows no way between the two, and `status=failed` for any other
  fault.

### translate languages

`openspot translate languages`

Prints the languages that `translate text` knows.

## The panel

### panel open

`openspot panel open`

Opens the panel, as its key does. Needs `app`. Fails in a read.

### panel close

`openspot panel close`

Closes the panel. Needs `app`. Fails in a read.

### panel reset

`openspot panel reset`

Puts the panel back in the middle of the screen, where it opens until you drag it again. Needs `app`. Fails in a read.

### panel type

`openspot panel type <text> [--pace <ms>] [--clear]`

Types the text into the field one character at a time, after the text the field holds. Needs `app`. Fails in a read.

- `--pace` sets the milliseconds between characters, 80 by default.
- `--clear` types it in place of the text the field holds.

### panel key

`openspot panel key <key>...`

Presses each key as the keyboard does, such as `return`, `escape`, `tab`, `up`, `down`, `cmd+k` or `shift+cmd+[`.
Needs `app`. Fails in a read.

### panel press

`openspot panel press <part>`

Presses a part of the open sheet by its id, such as a button. Needs `app`. Fails in a read.

### panel state

`openspot panel state [--json]`

Prints what the panel shows: `open=`, `text=`, `sheet=`, `route=`, `selected=`, `menu=`, `chips=` and `moving=`.

### panel wait

`openspot panel wait <key>=<value>... [--within <age>]`

Waits until `panel state` shows each fact, for 10 s or the age of `--within`, and fails with the first fact it missed.

- Each other `panel` call returns once its change is applied, so a script needs no pause between them.

### panel edit

`openspot panel edit`

Opens Arrange, where you pin your spots to the panel and take them off. Fails in a read.

### panel list

`openspot panel list [--json]`

Prints each of your spots, the ones off the panel first, with `panel=true` or `panel=false`.

### panel top

`openspot panel top <id> [--select]`

Puts a spot of yours at the top of the panel, as a drop in Arrange does. Fails in a read.

- The other spots move along after it, and the ones that no longer fit go off the panel.
- `--select` also clears the search and selects its card.

### search list

`openspot search list [--json]`

Prints each spot whose items join the panel's search, in the search's order, with `search=true` or `search=false`.

### search order

`openspot search order <id>...`

Puts the items of these spots first in the panel's search, in this order. Fails in a read.

### search on

`openspot search on <id>`

Puts a spot and its items back in the panel's search. Fails in a read.

### search off

`openspot search off <id>`

Keeps a spot and its items out of the panel's search. Fails in a read.

### search hide

`openspot search hide <id> <run>`

Keeps one item of a spot out of the panel's search. The item stays in the spot's own list. Fails in a read.

### search unhide

`openspot search unhide <id> <run>`

Puts an item hidden from the panel's search back in it. Fails in a read.

### search hidden

`openspot search hidden [--json]`

Prints each item hidden from the panel's search, with its spot and title.

### session open

`openspot session open <id>`

Opens again the session of a timeline entry as it was: its sheets, the sheet it showed and its text. Fails in a read.

- It asks the spot again and runs no action.

### session back

`openspot session back [steps]`

Goes to the session before, as `⇧⌘[` does. Fails in a read.

### session forward

`openspot session forward [steps]`

Goes to the session after, as `⇧⌘]` does, and past the newest one to the panel. Fails in a read.

## Spots and the Store

### spot list

`openspot spot list [--core] [--json]`

Prints an `item=<id>` record for each spot that the app loads.

- Each has its `state=` (`ready`, `access` or `review`) and its `uses=`.
- `needs=` names each macOS permission it needs that is denied or not asked yet, and `refused=` the uses it was
  refused.
- `last.<use>=` is the time of its last call of each use. `access.<use>=` names the permissions that the calls of a use
  need, and `maybe.<use>=` those they may need.
- `--core` prints each spot that comes with Openspot, with `own=` when a spot of your spots folder takes its place.

### spot add

`openspot spot add [git url | folder | file.spot | link to one spot] [--yes] [--replace | --keep-both]`

Adds a spot to your spots folder and records it in `spots.lock`. Needs `spots`. Fails in a read.

- A git spot comes at its newest commit. A source that `spots.lock` has already updates its spot.
- A link to one spot is an https address of a `.spot` file, or a GitHub link to a `.spot` folder, such as
  `https://github.com/owner/spots/tree/main/clock.spot`, which `store update` keeps up to date.
- Openspot adds such a link only when someone signed it, and leaves it off the panel.
- When your spots have its id, `--replace` moves yours to the Trash first, and `--keep-both` adds it under a new id.
- With no source, it adds each spot of `spots.lock` that is missing, at its commit.
- An update that needs a new use also needs `--yes`.

### spot allow

`openspot spot allow <id> <use>`

Lets a spot that `spot add` added make the calls of a use that its `spot.toml` doesn't name, and records the use in
`spots.lock`, as an update with `--yes` does. Only you can run it.

### spot remove

`openspot spot remove <id>`

Moves a spot that `spot add` or `store get` added to the Trash, and drops it from `spots.lock`. Its data stays. Needs
`spots`. Fails in a read.

### spot delete

`openspot spot delete <id>`

Moves a spot's folder to the Trash, as Remove in its ⌘K menu does. Its data stays. Needs `spots`. Fails in a read.

### spot edit

`openspot spot edit <id>`

Opens the Edit sheet of a spot, as Edit in its ⌘K menu does, or a file that doesn't load in the text editor. Needs
`spots`. Fails in a read.

### spot prompt

`openspot spot prompt <id>`

Copies a prompt that asks a coding agent to change a spot. Needs `spots`. Fails in a read.

- A spot that comes with Openspot refuses it, and `spot edit`, `spot delete`, `spot remove` and `prompt change` too.

### spot share

`openspot spot share <id>`

Shares a spot, as Share in its ⌘K menu does. Needs `spots`. Fails in a read.

### spot choose

`openspot spot choose <id>`

Asks for files, and drops the chosen ones on a spot that takes them, as a press of its card does. Fails in a read.

### spot review

`openspot spot review <id>`

Shows the whole text of a spot that comes with the app, and what of it runs by itself. Fails in a read.

- For a spot of a store, it opens its page in the Store, which shows the same review above its Install.

### spot verify

`openspot spot verify <file.spot | folder>`

Checks the proof of a spot: that each file is the one its last release signed, and that each release and account event
is signed and follows the one before.

- It prints who signed it, its version and what it was forked from, or the first fault.

### spot publish

`openspot spot publish <id | folder> <store folder>`

Signs a spot, by its id or its folder, as Share does, with the account of the app, and writes its signed folder into a
folder of a store, in place of an older copy. Only you can run it.

- Its own folder keeps only the id that Share writes.

### store list

`openspot store list [--json]`

Prints each spot of the store and its `step=`: `get`, or `added` once you have it. Needs `spots`.

- First it updates each spot that `store get` installed and you didn't edit, when its store has a newer version that
  asks for nothing new.
- `copy=` marks a spot whose update waits for `--yes` (`update`) and one you edited (`edited`).

### store get

`openspot store get <id> [--yes] [--replace] [--keep-both]`

Installs a spot of a store: copies its folder into your spots folder, where search finds it, and leaves it off the
panel. Needs `spots`. Fails in a read.

- A spot that the review would warn of prints the review and installs only with `--yes`.
- When your spots have its id, `--replace` moves yours to the Trash first, and `--keep-both` installs it under a new
  id, such as `ports-2`, and its own `openspot spot run ports` runs the copy.

### store update

`openspot store update [<id>] [--yes]`

Updates a spot that `store get` installed to the newest version of its store, or each such spot with no id. Needs
`spots`. Fails in a read.

- An update that asks for a new use, binding or power prints only what it adds and needs `--yes`.
- A spot you edited takes no update.

### store revert

`openspot store revert <id> [--yes]`

Moves a spot you edited to the Trash and installs the version of its store in its place. Its data stays. Needs `spots`.
Fails in a read.

- A version that asks for a new use, binding or power prints only what it adds and needs `--yes`.

### store add

`openspot store add <folder or link>`

Adds a folder of spot folders as a store, named like the folder, so that the Store lists its spots. Needs `spots`.
Fails in a read.

- A link to a public GitHub repository, such as `celishq/openspot/tree/main/examples`, adds each spot folder of the
  repository at any depth, or only those under the folder that the link names.

### store remove

`openspot store remove <folder or link>`

Removes a store that `store add` added, and deletes the copy that Openspot keeps of a GitHub store. The spots you got
from it stay. Needs `spots`. Fails in a read.

### store folders

`openspot store folders [--json]`

Prints the built-in store Openspot, then each store that `store add` added, with its name and whether its folder is
found. Needs `spots`.

### store open

`openspot store open [<id>] [--search <query>] [--file <spot folder or link>]`

Opens the Store, at the Openspot store when given nothing. Fails in a read.

- An id opens the page of a spot, and `--search` puts its words in the search.
- `--file` opens the review of a spot folder or of a link to one spot, which it can install.

## Build and check

[Build and check a spot](../build-and-check-a-spot.md) shows how these commands work together.

### guide

`openspot guide [address | --all | --find <words>...]`

Prints the map of the docs, with the address and the size of each part.

- An address prints one part, such as a page, a page/section, or the row of a key, a block, a class or a command.
- `--find` lists each part that holds every word, and `--all` prints the whole guide.

### help

`openspot help [noun [verb]] [--json]`

Prints every verb, grouped by what it's for, or the verbs of a noun and its guide when it has one.

### version

`openspot version`

Prints the version of Openspot, as `openspot --version` does.

### batch

`openspot batch`

Runs one call for each line of stdin, its words split at spaces, and prints `---` after the output of each.

- It stops at the first call that fails, and takes only a call that the app answers.

### schema

`openspot schema`

Prints the JSON Schema of `spot.toml`, which an editor checks the file with.

### types

`openspot types [id]`

Writes the types of a `.js` spot to `openspot.d.ts` beside it, and the types of a view to `Openspot.swift` beside the
views of a spot, and prints each file.

- With no id, it writes them for the spot of the current folder.

### spot new

`openspot spot new <name> [--from kind]`

Writes a spot folder that works, from the kind `button`, `list`, `number` or `form`. Needs `spots`.

### spot build

`openspot spot build <id>`

Runs the `build` of a spot's `spot.toml` when a file of its folder is newer than its program. Needs `spots`.

### spot run

`openspot spot run <id> [call] [--dry-run] [value]...`

Calls one handler of a spot as the app would, with its inputs checked and its bindings live, and prints its frame and
values. Needs `spots`.

- Each word after the handler is an input, `<name>=<value>`.
- `--dry-run` runs an action with `dry-run = true` as a read, which prints what it would do and changes nothing.

### spot actions

`openspot spot actions [id]`

Prints each action of a spot, or of every spot, and each command of its uses, with their inputs and outputs as JSON
Schema.

### spot log

`openspot spot log <id>`

Prints the last calls of a spot, with their stdin, stdout, stderr and exit code. Needs `spots`.

### spot stats

`openspot spot stats [--days n] [--spot id] [--by version] [--json | --openmetrics]`

Prints what each spot cost and used.

- [The stats guide](../../app/Help/stats.md) explains each row and flag.

### check spots

`openspot check spots [--json] [folder]`

Runs each `build` that is due, loads and runs each spot of the folder once, and prints a `fault` block for each error.

- On stderr, it notes each spot that takes a way past a shell script, and each that tells another app to act with
  `osascript`, which the spot sandbox refuses.

### check sheet

`openspot check sheet`

Reports the faults of a sheet on stdin.

### render sheet

`openspot render sheet [--view file] <file.png>`

Draws the sheet on stdin to a picture, with its view from a Swift file.

### render card

`openspot render card <size> <file.png>`

Draws the card of the sheet on stdin at a size, such as `wide`, to a picture.

### render spot

`openspot render spot <id> [--sample <name>] [--card <size>] [--light] <file.png>`

Draws the sheet of an installed spot, or with `--card` its card, in the dark appearance, or the light one with
`--light`.

- With `--sample`, it draws one of its samples, such as `1-sunny-morning`, and runs none of its code.

### render panel

`openspot render panel [--arrange] [--search <query>] [--swap <id>] [--hold] [--light] <file.png>`

Draws the panel with each installed spot on it, dark or light.

- `--search` alone draws what a search finds.
- `--arrange` draws Arrange over a screen, with the words of `--search` and the spot of `--swap` lifted over the last
  card.
- `--hold` draws the panel while `⌘` is held.

### render settings

`openspot render settings [--at <where>] [--light] [--smallest] <file.png>`

Draws the Settings window, opened at a place as `app settings --at` opens it, dark or light.

- `--smallest` draws it at its smallest size with its widest sidebar.

### render playground

`openspot render playground [--at <page>] [--light] <file.png>`

Draws the Playground window, opened at a page as `playground open` opens it, dark or light.

### render store

`openspot render store [--place <name>] [--spot <id>] [--sample <id>] [--sheet] [--modal] [--add choice|folder|github] [--link <text>] [--light] <file.png>`

Draws the window of the Store, dark or light, at My spots or at the place that `--place` names, such as `Openspot`.

- `--spot` opens the page of a spot, `--sample` picks its sample, and `--sheet` draws that sample as its sheet.
- `--modal` draws alone the modal that Install on its card opens.
- `--add` draws the sheet of Add Store at its choice of kind or at the form of one kind, and `--link` types a link into
  the GitHub form.

### playground open

`openspot playground open [<page>]`

Opens the Playground, at a page such as `block/text`, `example/<name>` or `mine/<name>`. Fails in a read.

### prompt new

`openspot prompt new <words>...`

Prints a prompt that asks a coding agent to build a spot that does what the words say.

### prompt change

`openspot prompt change <id> [--failure <text>] [words]...`

Prints a prompt that asks a coding agent to change a spot as the words say, with what the stats counted of it over 14
days.

- With no words, its goal follows those counts, or else a review of the spot.

### prompt theme

`openspot prompt theme <name> <words>...`

Prints a prompt that asks a coding agent to change a theme as the words say.

## Openspot

### app status

`openspot app status [--json]`

Prints the state of the app as one block: `version`, `panel-key`, `fix-key`, `slow`, `login`, `link`, `update`,
`calls` and `firstLaunch`.

### app settings

`openspot app settings [--at <where>]`

Opens the Settings window, at a place when one is given. Fails in a read.

- A place is `access`, `access/<id>`, `spot/<id>`, `row/<spot>/<key>`, `attention`, `general`, `keys`, `look`,
  `account`, `context-menu`, `developer` or `search/<words>`.

### app quit

`openspot app quit`

Ends the running app. Needs `app`. Fails in a read.

### app restart

`openspot app restart`

Ends the running app and starts it again. Needs `app`. Fails in a read.

- A guided grant at a step that needs the start, such as Screen Recording, opens again at that step.

### app forget

`openspot app forget`

Moves the settings, spots, data and caches of Openspot to the Trash, removes its account key and the secrets of its
spots from the Keychain, then quits, so its next start is a first start. Fails in a read.

- The app stays.
- It asks for Touch ID or your password first.
- Only Openspot's own spots can run it.

### update check

`openspot update check`

Asks for a new version of the app now. Needs `app`. Fails in a read.

### update install

`openspot update install`

Restarts the app into the update that it downloaded. Needs `app`. Fails in a read.

### theme list

`openspot theme list [--json]`

Prints an `item=<name>` record for each theme, with its colours.

- `builtin=true` and `used=true` mark the built-in theme and the one in use.
- The colours are `dark.background=`, `dark.ink=`, `dark.accent=`, and the same of `light`.

### theme use

`openspot theme use <name>`

Draws Openspot with a theme. Needs `app`. Fails in a read.

### theme new

`openspot theme new`

Makes a theme with the values of the built-in one, and uses it. Needs `app`. Fails in a read.

### theme duplicate

`openspot theme duplicate [name]`

Copies the theme in use, or the named one, and uses the copy. Needs `app`. Fails in a read.

### theme rename

`openspot theme rename <name> <new name>`

Renames a theme. Needs `app`. Fails in a read.

### theme delete

`openspot theme delete <name>`

Moves a theme to the Trash. Deleting the one in use switches to the built-in one. Needs `app`. Fails in a read.

### theme open

`openspot theme open [name]`

Opens the file of the theme in use, or the named one, in the text editor. Needs `app`. Fails in a read.

- A built-in theme can't change, so it opens a copy, which it uses.

### theme reload

`openspot theme reload`

Reads the theme in use again from its file, and draws with it. Needs `app`. Fails in a read.

### account show

`openspot account show [--json]`

Prints the public facts of the account that signs what you share: `signedIn`, `npub`, `handle`, `since`, `claimed`,
`backedUp` and `sync`.

### account new

`openspot account new [<handle>]`

Makes the account key, with the handle, such as `tony` or `tony@openspot.sh`, and prints the account's record. Only
Openspot's own spots can run it.

- It claims the handle on the first registry. A handle that the registry can't claim now stays unclaimed, and Openspot
  claims it at its next launch.

### account sign-out

`openspot account sign-out`

Removes the account key from this Mac, and from iCloud Keychain when it is kept there. Only Openspot's own spots can
run it.

### account sync

`openspot account sync on`

Keeps the account key in iCloud Keychain; `off` keeps it only on this Mac. Only Openspot's own spots can run it.

## Write a message

A notification or a failure line says what happened and what to do next, in one or two calm sentences.

- Say what still worked, and the step that fixes the rest.
- Put each key in backticks.
- The title says what happened, and the detail adds one fact or the next step.
- A failure line of an attachment source shows in three short lines at most.
- Keep it under 90 characters, since Openspot cuts a longer one.
- Instead of `Oops! Something went wrong.`, write `Openspot cannot find a screenshot.`
- Instead of `Error 1: osascript failed.`, write
  ``Copied, but Openspot cannot paste. Press `⌘V`, or allow Openspot in Accessibility.``
