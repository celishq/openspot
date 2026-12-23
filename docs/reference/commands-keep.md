# What your spot keeps

These commands keep your spot's settings, actions, files, caches, timers and timeline:

```sh
openspot setting get token
openspot action add standup --title Stand-up
openspot file read notes.txt
openspot timer add 2026-11-24T09:25:00+01:00 remind
openspot timeline list
```

| Noun       | Does                                      |
| ---------- | ----------------------------------------- |
| `setting`  | Reads, keeps and removes settings.        |
| `action`   | Adds, changes and removes actions.        |
| `file`     | Opens, reads, writes and removes files.   |
| `folder`   | Asks people for a folder.                 |
| `cache`    | Keeps values that expire.                 |
| `timer`    | Runs an action at a time.                 |
| `timeline` | Adds, finds and forgets timeline entries. |

## Paths

- A relative path is in the spot's data folder, which `file write` creates.
- `~/` is the home folder.
- Typed in Terminal, `file open` takes a relative path in the spot's folder.
- Outside the data folder and the temp folders, `file write` and `file remove` need the folder in
  [`files`](spot-toml.md#files).

<details>
<summary><code>setting get</code> — Prints a setting.</summary>

## setting get

`openspot setting get [--spot <id>] <key>`

Needs no use. Works in a read. Any spot can run it.

Prints a setting, such as a `secret`, which never comes on stdin, or nothing.

- A secret prints as `•••`, except to a run of its own spot.
- `--spot` reads another spot's setting, which needs `spots`.

</details>

<details>
<summary><code>setting set</code> — Keeps or removes a setting.</summary>

## setting set

`openspot setting set [--spot <id>] <key> [value]`

Needs no use. Works in a read. Any spot can run it.

Keeps a setting, or removes it with no value.

- Openspot keeps these keys of each spot for people:
  - `menubar`, `search`, `search-items`, `attachment` and `menu`, each `true` or `false`.
  - `open`, `float` and `key.<command>`, a key such as `ctrl+option+k`, or `shake`, where `none` takes it away.
  - `panel-shortcut`, a key that works while the panel shows, such as `cmd+1`.
  - `alias`, a word that finds the spot.
- The spot `openspot` keeps `login`, `auto-update`, `link`, `slow`, `panel-key`, `fix-key`, `theme`, the name of a theme,
  `registries`, domains such as `openspot.sh` split by commas, `stores`, each a relay and a Blossom server split by
  a space, the stores split by commas, `channels-server`, the address where new channels take messages, which no value resets,
  `restore-within`, which is `30 seconds`, `90 seconds`, `5 minutes` or `1 hour`, and `undo-within`, which is `5 seconds`,
  `10 seconds`, `20 seconds` or `30 seconds`.
- Each of these keys fails in a read, and needs `app` when a spot sets it. `attachment` and `menu` do neither.
  `restore-within` and `undo-within` need no use.
- `--spot` changes another spot's setting, which needs `spots`.
- A spot can't set [`files`](spot-toml.md#files). Only you change it, under Folders it reads and changes in the spot's
  Settings, or in Terminal.

</details>

<details>
<summary><code>setting list</code> — Prints a record for each row of Settings.</summary>

## setting list

`openspot setting list [--spot <id>] [--json]`

Needs `spots`. Works in a read. Any spot can run it.

Prints a record for each row of Settings, of the app and of each spot, or of one spot, `openspot` for the app.

- Each record has `item=`, `spot=`, `name=` (the spot's name), `key=` (what `setting set` takes), `title=`, `value=`
  (`set` for a secret), `kind=`, `section=`, `icon=` and `detail=`.
- A choice also has its `options=` and `default=`. A file has `takes=`, the kinds it takes.
- An action's key has `changeable=true` when people can change the action, and `turns=true` when
  it can share its key with other actions, which then run in turn.
- With `--spot` and its own id, a spot needs no use.

</details>

<details>
<summary><code>setting change</code> — Runs the action of a setting.</summary>

## setting change

`openspot setting change [--spot <id>] <key>`

Needs no use. Fails in a read. Any spot can run it.

Runs the action of the setting in the panel, which can ask with a form.

- A `text` setting with the name of one of the spot's `[actions]` shows Choose… on its row, in place of a text field.
  Choose… runs this change, and its form opens as a sheet of the Hub window.
- `key.<action>` opens a page that records the action's shortcut, such as
  `openspot setting change key.standup`. People press the keys, so your spot needs no use for it.
- A form whose one field is a choice sends each tick at once, and Done closes it.

</details>

<details>
<summary><code>setting remove</code> — Removes a value, a secret too.</summary>

## setting remove

`openspot setting remove [--spot <id>] <key>`

Needs `spots`. Fails in a read. Only you can run it.

Removes a value, a secret too. You can also remove one in Settings.

</details>

<details>
<summary><code>action add</code> — Adds or changes an action of your spot.</summary>

## action add

`openspot action add <id> [--title <words>] [--icon <icon>] [--value <text>] [--spot <spot>]`

Needs no use. Works in a read. Any spot can run it.

Adds an action to your spot while it runs. People find it, give it a shortcut and press it as they do an action of
`spot.toml`, and Openspot runs `<program> <id>`.

- An `<id>` your spot has already, in `spot.toml` too, keeps what you don't name. So `--title` alone renames an action.
- Each press gets the action's `--value` as `input.openspot.value=`.
- A new action needs `--title`. A spot adds 100 at most.
- `--spot` names another spot, which needs the use `spots`.
- [Let people add actions](../act/actions.md#let-people-add-actions) shows it at work.

</details>

<details>
<summary><code>action list</code> — Prints each action your spot has now.</summary>

## action list

`openspot action list [--spot <spot>]`

Needs no use. Works in a read. Any spot can run it.

Prints an item for each titled action your spot has now: its id, its title, its icon and its value.
`--spot` names another spot, which needs the use `spots`.

</details>

<details>
<summary><code>action remove</code> — Removes an action and its shortcut.</summary>

## action remove

`openspot action remove <id> [--spot <spot>]`

Needs no use. Works in a read. Any spot can run it.

Removes an action and its shortcut, also an action of `spot.toml`. `openspot action add <id>` brings one of `spot.toml` back.
`--spot` names another spot, which needs the use `spots`.

</details>

<details>
<summary><code>file open</code> — Opens files in their app or Finder.</summary>

## file open

`openspot file open <path>... [--reveal]`

Needs no use. Fails in a read. Any spot can run it.

Opens each file in its app, or with `--reveal` shows them in Finder. It also opens a pane of System Settings, such as
`x-apple.systempreferences:com.apple.Localization-Settings.extension`, and no other link: a spot opens a page with
[`browser open`](commands-work.md#browser-open).

</details>

<details>
<summary><code>file read</code> — Prints the text of a file.</summary>

## file read

`openspot file read <path>`

Needs no use. Works in a read. Any spot can run it.

Prints the text of a file.

</details>

<details>
<summary><code>file write</code> — Writes stdin as the whole file.</summary>

## file write

`openspot file write <path>`

Needs no use. Fails in a read. Any spot can run it.

Writes stdin as the whole file, in a folder that is there already.

- From JavaScript, call `await env.file.write(path, { stdin: text })`.

</details>

<details>
<summary><code>file remove</code> — Moves a file to the Trash.</summary>

## file remove

`openspot file remove <path> [--force]`

Needs no use. Fails in a read. Any spot can run it.

Moves a file to the Trash, or with `--force` deletes it.

- It removes no folder.

</details>

<details>
<summary><code>folder pick</code> — Prints the folder people pick.</summary>

## folder pick

`openspot folder pick`

Needs no use. Fails in a read. Any spot can run it.

Prints the folder people pick, or nothing after Cancel.

</details>

<details>
<summary><code>cache get</code> — Prints a kept value, filled when needed.</summary>

## cache get

`openspot cache get <name>`

Needs no use. Works in a read. Any spot can run it.

Prints the value your spot keeps as `<name>`, and runs its filler when it's missing or old.

- The filler is the word `openspot.cache.<name>`, which runs in the background, one run at a time.
- Nothing runs on a clock, so a cache that no one reads never fills.

</details>

<details>
<summary><code>cache age</code> — Prints the seconds since a value was kept.</summary>

## cache age

`openspot cache age <name>`

Needs no use. Works in a read. Any spot can run it.

Prints the seconds since your spot kept `<name>`, or nothing.

</details>

<details>
<summary><code>cache set</code> — Keeps stdin as a value.</summary>

## cache set

`openspot cache set <name>`

Needs no use. Works in a read. Any spot can run it.

Keeps stdin as `<name>`. When the value changed, Openspot asks your spot again for the panel's search, shows its
open sheet again, shows its card again while the open panel holds it, and reads the rows of its [`[item]` settings](spot-toml.md#item-the-rows-your-spot-gives) again.

- A spot keeps 16 MB at most.
- The cache lives in Openspot's caches folder and lasts through a restart. Openspot may drop it from memory when the
  Mac runs low, and macOS may clear the folder.

</details>

<details>
<summary><code>timer add</code> — Runs an action at a time.</summary>

## timer add

`openspot timer add <time> <action> [<name>=<value>...]`

Needs `timer`. Works in a read. Any spot can run it.

Runs an action of your spot at an ISO 8601 time, or `someday`, and prints the timer's id.

- A spot holds 1,000 timers at most, and the inputs of each hold 4 KB at most.
- [Run once, at a time](../react/on-a-schedule.md#run-once-at-a-time) shows it at work.

</details>

<details>
<summary><code>timer list</code> — Prints each timer of your spot.</summary>

## timer list

`openspot timer list`

Needs `timer`. Works in a read. Any spot can run it.

Prints an item for each timer of your spot: its id, its action as the title, its time in `at`, and each input as
`input.<name>`.

</details>

<details>
<summary><code>timer remove</code> — Removes a timer.</summary>

## timer remove

`openspot timer remove <id>`

Needs `timer`. Works in a read. Any spot can run it.

Removes a timer of your spot.

</details>

<details>
<summary><code>timeline add</code> — Adds an entry to your spot's timeline.</summary>

## timeline add

`openspot timeline add [<key>=<value>...]`

Needs `timeline`. Works in a read. Any spot can run it.

Adds an [entry](../remember/timeline.md) to your spot's timeline and prints its id.

- An entry holds one value: `text=`, `url=`, or `file=` once for each file. The command takes it as words or as lines
  on stdin, and adds nothing without one.
- `title=`, `detail=` and `icon=` draw the entry, and `app=` names the bundle ID of the app it came from.
- `key=` names the entry. An add with the same key moves that entry to the top with the new value.
- `tag=` adds a tag, once for each tag.
- `at=` sets a past time in ISO 8601. Without it, the entry takes the time of the add.
- `picture=` keeps a picture of up to 25 MB with the entry, encrypted, such as a preview of what it holds. `timeline list`
  prints `picture=true`, and [timeline picture](#timeline-picture) prints the picture.
- `keep=` ends the entry after a span, such as `keep=1h` or `keep=90d`. With none, it ends after 30 days.
- A text that is a secret, such as an API key, a token, a card number, an IBAN or a private key, lasts an hour.
  `timeline list` prints it masked with `secret=true`, a search never finds it, and `timeline get` prints it whole.
- A [peek](../show/peek.md) on stdin after the value is kept with the entry, with a copy of each picture;
  [Who may call](spot-toml.md#who-may-call) says which buttons it keeps. By default, a peek over 8 KB fails, and the
  entry is kept without it.

</details>

<details>
<summary><code>timeline get</code> — Prints the whole value of an entry.</summary>

## timeline get

`openspot timeline get <id>`

Needs `timeline`. Works in a read. Any spot can run it.

Prints the whole value of an entry: its text, its link, or a line for each file.

</details>

<details>
<summary><code>timeline list</code> — Prints each entry, newest first.</summary>

## timeline list

`openspot timeline list [--spot id] [--all] [--about id] [--within age] [--search words] [--order newest|oldest] [--after id] [--limit n]`

Needs `timeline`. Works in a read. Any spot can run it.

Prints an item for each entry of your spot's timeline, newest first.

- Each item holds its `kind` and its kept peek.
- While a spot that read a timeline has its sheet open, another spot's add to that timeline runs its `show` again.
- [The timeline guide](timeline-and-sessions.md) tells what each flag and search word does.

</details>

<details>
<summary><code>timeline forget</code> — Takes an entry out.</summary>

## timeline forget

`openspot timeline forget <id>`

Needs `timeline`. Works in a read. Any spot can run it.

Takes an entry out.

</details>

<details>
<summary><code>timeline restore</code> — Brings back an entry within 10 minutes.</summary>

## timeline restore

`openspot timeline restore <id>`

Needs `timeline`. Works in a read. Any spot can run it.

Brings back an entry that `timeline forget` took out, within 10 minutes.

</details>

<details>
<summary><code>timeline tag</code> — Adds a tag to an entry.</summary>

## timeline tag

`openspot timeline tag <id> <tag>`

Needs `timeline`. Works in a read. Any spot can run it.

Adds a tag to an entry, such as `work`, which `tag:work` finds.

- `failure` and `session` are Openspot's, and fail with exit code 2.

</details>

<details>
<summary><code>timeline untag</code> — Takes a tag away from an entry.</summary>

## timeline untag

`openspot timeline untag <id> <tag>`

Needs `timeline`. Works in a read. Any spot can run it.

Takes a tag away from an entry.

</details>

<details>
<summary><code>timeline pause</code> — Adds nothing to any timeline for a while.</summary>

## timeline pause

`openspot timeline pause <age>`

Needs `timeline`. Works in a read. Only you can run it.

Adds nothing to any timeline for the age, such as `1h`.

</details>

<details>
<summary><code>timeline resume</code> — Ends a pause of the timeline.</summary>

## timeline resume

`openspot timeline resume`

Needs `timeline`. Works in a read. Only you can run it.

Ends a pause of the timeline.

</details>

<details>
<summary><code>timeline picture</code> — Prints or keeps the picture of an entry.</summary>

## timeline picture

`openspot timeline picture <id> [file | -] [--add]`

Needs `timeline`. Works in a read. Any spot can run it.

Writes the picture of an entry to the file, or to stdout with `-`. With `--add`, it keeps the picture on stdin with an
entry of your own spot instead, such as one that `openspot screen shot window:front -` printed.

</details>

<details>
<summary><code>timeline open</code> — Opens the Timeline window.</summary>

## timeline open

`openspot timeline open [--spot id]`

Needs `timeline`. Fails in a read. Any spot can run it.

Opens the window of the Timeline: what your spots kept over the last week, newest first, with a preview of each entry.
`--spot` shows only that spot's entries, as `⌘Y` on its card does. `↑` and `↓` step through the entries, and Return
copies the selected ones.

</details>

<details>
<summary><code>timeline lock</code> — Locks the timeline until Touch ID unlocks it.</summary>

## timeline lock

`openspot timeline lock`

Needs `timeline`. Works in a read. Any spot can run it.

Locks every timeline at once. While it's locked, `timeline list` and `timeline get` fail with exit code 3, and
`timeline add` still adds. Openspot also locks it at launch and after 15 minutes with no read.

</details>

<details>
<summary><code>timeline unlock</code> — Unlocks the timeline with Touch ID.</summary>

## timeline unlock

`openspot timeline unlock`

Needs `timeline`. Works in a read. Any spot can run it.

Asks for Touch ID or your login password, then unlocks every timeline for 15 minutes from its last read. Each sheet that
reads a timeline shows again.

</details>

<details>
<summary><code>timeline delete</code> — Deletes the newest entries for good.</summary>

## timeline delete

`openspot timeline delete <age> [--spot <id>]`

Needs `timeline`. Works in a read. Only you can run it.

Deletes each entry newer than the age, such as `15m`, with its files, and prints how many went. `--spot` deletes only the
entries of one spot. A deleted entry doesn't come back, so the Timeline's Delete the Last 15 Minutes waits behind a toast
first.

</details>
