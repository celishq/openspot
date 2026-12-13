# What your spot keeps

These commands keep your spot's settings, files, caches, timers and timeline:

```sh
openspot setting get token
openspot file read notes.txt
openspot timer add 2026-11-24T09:25:00+01:00 remind
openspot timeline list
```

| Command | What it does |
| --- | --- |
| [`setting get`](#setting-get) | Prints a setting. |
| [`setting set`](#setting-set) | Keeps or removes a setting. |
| [`setting list`](#setting-list) | Prints a record for each row of Settings. |
| [`setting change`](#setting-change) | Runs the action of a setting. |
| [`setting remove`](#setting-remove) | Removes a value, a secret too. |
| [`file open`](#file-open) | Opens files in their app or Finder. |
| [`file read`](#file-read) | Prints the text of a file. |
| [`file write`](#file-write) | Writes stdin as the whole file. |
| [`file remove`](#file-remove) | Moves a file to the Trash. |
| [`folder pick`](#folder-pick) | Prints the folder people pick. |
| [`cache get`](#cache-get) | Prints a kept value, filled when needed. |
| [`cache age`](#cache-age) | Prints the seconds since a value was kept. |
| [`cache set`](#cache-set) | Keeps stdin as a value. |
| [`timer add`](#timer-add) | Runs an action at a time. |
| [`timer list`](#timer-list) | Prints each timer of your spot. |
| [`timer remove`](#timer-remove) | Removes a timer. |
| [`timeline add`](#timeline-add) | Adds an entry to your spot's timeline. |
| [`timeline get`](#timeline-get) | Prints the whole value of an entry. |
| [`timeline list`](#timeline-list) | Prints each entry, newest first. |
| [`timeline forget`](#timeline-forget) | Takes an entry out. |
| [`timeline restore`](#timeline-restore) | Brings back an entry within 10 minutes. |
| [`timeline tag`](#timeline-tag) | Adds a tag to an entry. |
| [`timeline untag`](#timeline-untag) | Takes a tag away from an entry. |
| [`timeline keep`](#timeline-keep) | Sets how many days entries stay. |
| [`timeline pause`](#timeline-pause) | Adds nothing to any timeline for a while. |
| [`timeline resume`](#timeline-resume) | Ends a pause of the timeline. |

## Paths

- A relative path is in the spot's data folder, which `file write` creates.
- `~/` is the home folder.
- Typed in Terminal, `file open` takes a relative path in the spot's folder.
- Outside the data folder and the temp folders, `file write` and `file remove` need the folder in
  [`files`](spot-toml.md#files).

## setting get

`openspot setting get [--spot <id>] <key>`

Prints a setting, such as a `secret`, which never comes on stdin, or nothing.

- A secret prints as `•••`, except to a run of its own spot.
- `--spot` reads another spot's setting, which needs `spots`.

## setting set

`openspot setting set [--spot <id>] <key> [value]`

Keeps a setting, or removes it with no value.

<details><summary>Details</summary>

- `openspot help setting` lists the keys that Openspot keeps for people, such as `menubar` and `float`, and those of
  the spot `openspot`.
- A key that Openspot keeps for people fails in a read.
- `--spot` changes another spot's setting, which needs `spots`.
- A spot can't set [`files`](spot-toml.md#files). Only you change it, under Folders it writes to in the spot's
  Settings, or in Terminal.

</details>

## setting list

`openspot setting list [--spot <id>] [--json]`

Prints a record for each row of Settings, of the app and of each spot, or of one spot, `openspot` for the app. Needs
`spots`.

- Each record has `item=`, `spot=`, `name=` (the spot's name), `key=` (what `setting set` takes), `title=`, `value=`
  (`set` for a secret), `kind=`, `section=`, `icon=` and `detail=`.
- A choice also has its `options=` and `default=`.

## setting change

`openspot setting change [--spot <id>] <key>`

Runs the action of the setting in the panel, which can ask with a form. Fails in a read.

- A `text` setting with the name of one of the spot's `[actions]` shows Choose… on its row, in place of a text field.
  Choose… runs this change, and its form opens as a sheet of the Hub window.
- A form whose one field is a choice sends each tick at once, and Done closes it.

## setting remove

`openspot setting remove [--spot <id>] <key>`

Removes a value, a secret too. Only you can run it, in Settings or in Terminal.

## file open

`openspot file open <path>... [--reveal]`

Opens each file in its app, or with `--reveal` shows them in Finder. Fails in a read.

## file read

`openspot file read <path>`

Prints the text of a file.

## file write

`openspot file write <path>`

Writes stdin as the whole file, in a folder that is there already. Fails in a read.

- From JavaScript, call `openspot.call(["file", "write", path], text)`.

## file remove

`openspot file remove <path> [--force]`

Moves a file to the Trash, or with `--force` deletes it. Fails in a read.

- It removes no folder.

## folder pick

`openspot folder pick`

Prints the folder people pick, or nothing after Cancel. Fails in a read.

## cache get

`openspot cache get <name>`

Prints the value your spot keeps as `<name>`, and runs its filler when it's missing or old.

- The filler is the word `openspot.cache.<name>`, which runs in the background, one run at a time.
- Nothing runs on a clock, so a cache that no one reads never fills.

## cache age

`openspot cache age <name>`

Prints the seconds since your spot kept `<name>`, or nothing.

## cache set

`openspot cache set <name>`

Keeps stdin as `<name>`. When the value changed, Openspot asks your spot again for the panel's search, and shows its
open sheet again.

- A spot keeps 16 MB at most.
- The cache lives in Openspot's caches folder and lasts through a restart. Openspot may drop it from memory when the
  Mac runs low, and macOS may clear the folder.

## timer add

`openspot timer add <time> <action> [<name>=<value>...]`

Runs an action of your spot at an ISO 8601 time, or `someday`, and prints the timer's id. Needs `timer`.

- [Run once, at a time](../react/on-a-schedule.md#run-once-at-a-time) shows it at work.

## timer list

`openspot timer list`

Prints an item for each timer of your spot: its id, its action as the title, its time in `at`, and each input as
`input.<name>`. Needs `timer`.

## timer remove

`openspot timer remove <id>`

Removes a timer of your spot. Needs `timer`.

## timeline add

`openspot timeline add [<key>=<value>...]`

Adds an [entry](../remember/timeline.md) to your spot's timeline and prints its id. Needs `timeline`. Works in a read.

<details><summary>Details</summary>

- An entry holds one value: `text=`, `url=`, or `file=` once for each file. The command takes it as words or as lines
  on stdin, and adds nothing without one.
- `title=`, `detail=` and `icon=` draw the entry, and `app=` names the bundle ID of the app it came from.
- `key=` names the entry. An add with the same key moves that entry to the top with the new value.
- `tag=` adds a tag, once for each tag.
- `at=` sets a past time in ISO 8601. Without it, the entry takes the time of the add.
- A [peek](../show/peek.md) on stdin after the value is kept with the entry, with a copy of each picture;
  [Who may call](spot-toml.md#who-may-call) says which buttons it keeps. By default, a peek over 8 KB fails, and the
  entry is kept without it.

</details>

## timeline get

`openspot timeline get <id>`

Prints the whole value of an entry: its text, its link, or a line for each file. Needs `timeline`.

## timeline list

`openspot timeline list [flags]`

Prints an item for each entry of your spot's timeline, newest first. Needs `timeline`.

<details><summary>Details</summary>

- Each item holds its `kind` and its kept peek.
- While a spot that read a timeline has its sheet open, another spot's add to that timeline runs its `show` again.
- [The timeline guide](../../app/Help/timeline.md) has every flag and search word.

</details>

## timeline forget

`openspot timeline forget <id>`

Takes an entry out. Needs `timeline`.

## timeline restore

`openspot timeline restore <id>`

Brings back an entry that `timeline forget` took out, within 10 minutes. Needs `timeline`.

## timeline tag

`openspot timeline tag <id> <tag>`

Adds a tag to an entry, such as `pinned`, which Keep for never removes. Needs `timeline`.

- `failure` and `session` are Openspot's, and fail with exit code 2.

## timeline untag

`openspot timeline untag <id> <tag>`

Takes a tag away from an entry. Needs `timeline`.

## timeline keep

`openspot timeline keep <days>`

Keeps each entry for the days, 30 by default, and drops what is older. Only you can run it.

## timeline pause

`openspot timeline pause <age>`

Adds nothing to any timeline for the age, such as `1h`. Only you can run it.

## timeline resume

`openspot timeline resume`

Ends a pause of the timeline. Only you can run it.
