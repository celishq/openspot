# What your spot keeps

These commands keep your spot's settings, actions, files, caches, timers, timeline and channels:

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
| `open`     | Opens files, apps and links.              |
| `file`     | Reads, writes and removes files.          |
| `folder`   | Asks people for a folder.                 |
| `cache`    | Keeps values that expire.                 |
| `timer`    | Runs an action at a time.                 |
| `timeline` | Adds, finds and forgets timeline entries. |
| `channel`  | Lists your channels, and answers a message. |

## What each command needs

| Command            | Use        | In a read | Who      |
| ------------------ | ---------- | --------- | -------- |
| `setting get`      | None       | Works     | Any spot |
| `setting set`      | None       | Works     | Any spot |
| `setting list`     | `spots`    | Works     | Any spot |
| `setting change`   | None       | Fails     | Any spot |
| `setting remove`   | `spots`    | Fails     | You      |
| `action add`       | None       | Works     | Any spot |
| `action list`      | None       | Works     | Any spot |
| `action remove`    | None       | Works     | Any spot |
| `open`             | None       | Fails     | Any spot |
| `file open`        | None       | Fails     | Any spot |
| `file read`        | None       | Works     | Any spot |
| `file write`       | None       | Fails     | Any spot |
| `file remove`      | None       | Fails     | Any spot |
| `folder pick`      | None       | Fails     | Any spot |
| `cache get`        | None       | Works     | Any spot |
| `cache age`        | None       | Works     | Any spot |
| `cache set`        | None       | Works     | Any spot |
| `timer add`        | None       | Works     | Any spot |
| `timer list`       | None       | Works     | Any spot |
| `timer remove`     | None       | Works     | Any spot |
| `timeline add`     | None       | Works     | Any spot |
| `timeline get`     | None       | Works     | Any spot |
| `timeline list`    | None       | Works     | Any spot |
| `timeline forget`  | None       | Works     | Any spot |
| `timeline restore` | None       | Works     | Any spot |
| `timeline tag`     | None       | Works     | Any spot |
| `timeline untag`   | None       | Works     | Any spot |
| `timeline pause`   | None       | Works     | You      |
| `timeline resume`  | None       | Works     | You      |
| `timeline picture` | None       | Works     | Any spot |
| `timeline open`    | None       | Fails     | Any spot |
| `timeline lock`    | None       | Works     | Any spot |
| `timeline unlock`  | None       | Works     | Any spot |
| `timeline delete`  | None       | Works     | You      |
| `channel list`     | None       | Works     | Any spot |
| `channel add`      | None       | Fails     | You, or a press of your spot |
| `channel remove`   | None       | Fails     | You      |
| `channel answer`   | None       | Fails     | Any spot |

## Paths

- A relative path is in the spot's data folder, which `file write` creates. `~/` is the home folder.
- Typed in Terminal, `openspot open` takes a relative path in the spot's folder.
- Outside the data folder and the temp folders, `file write` and `file remove` need the folder in
  [`files`](spot-toml.md#files).

<details>
<summary><code>setting get</code> — Prints a setting.</summary>

## setting get

`openspot setting get [--spot <id>] <key>`

- A `secret` never comes on stdin, so read it here. To any run but its own spot's, it prints as `•••`.
- It prints nothing when the setting has no value.
- `--spot` names another spot, and then it needs `spots`.

</details>

<details>
<summary><code>setting set</code> — Keeps or removes a setting.</summary>

## setting set

`openspot setting set [--spot <id>] <key> [value]`

With no value, it removes the setting. Openspot keeps these keys of each spot for people:

| Key                                                       | Takes                                                          |
| --------------------------------------------------------- | -------------------------------------------------------------- |
| `menubar`, `search`, `search-items`, `attachment`, `menu` | `true` or `false`. `setting get` prints which, set or not.     |
| `open`, `float`, `key.<command>`                          | A key, such as `ctrl+option+k`, or `shake`. No value takes the key away. |
| `panel-shortcut`                                          | `cmd` with a letter or a digit, such as `cmd+1`, that has no [use in the panel](../use/keys.md) yet. |
| `alias`                                                   | A word that finds the spot.                                    |

The spot `openspot` keeps these:

| Key                                    | Takes                                                                       |
| -------------------------------------- | --------------------------------------------------------------------------- |
| `login`, `auto-update`, `link`, `agent-access`, `slow` | `true` or `false`. |
| `panel-key`, `fix-key`                 | A key.                                                                      |
| `theme`                                | The name of a theme.                                                        |
| `registries`                           | Domains, such as `openspot.sh`, split by commas.                            |
| `stores`                               | Stores split by commas, each a relay and a Blossom server split by a space. |
| `channels-server`                      | The address where new channels take messages. No value resets it.           |
| `restore-within`                       | `30 seconds`, `90 seconds`, `5 minutes` or `1 hour`.                        |
| `undo-within`                          | `5 seconds`, `10 seconds`, `20 seconds` or `30 seconds`.                    |
| `sound`                                | `None`, a macOS sound, such as `Glass`, or the full path of an audio file.  |
| `sound-repeat`                         | `Once` or `Until Clicked`.                                                  |

- Each key in these tables fails in a read, and needs `app` when a spot sets it. `attachment` and `menu` do neither, and
  `restore-within` and `undo-within` need no use.
- `--spot` names another spot, and then it needs `spots`.
- A value that the [type](spot-toml.md#settings) of the setting doesn't take fails, and the old value stays.
- A spot that declares [`sound = {}`](spot-toml.md#settings) has `sound` and `sound-repeat` too. Only you set them, and with
  no value they follow Openspot's.
- A spot can't set [`files`](spot-toml.md#files). Only you change it, in the spot's Settings or in Terminal.

</details>

<details>
<summary><code>setting list</code> — Prints a record for each row of Settings.</summary>

## setting list

`openspot setting list [--spot <id>] [--json]`

It prints the rows of the app and of each spot, or of one spot, `openspot` for the app. A spot that names itself with
`--spot` needs no use.

- Each record has `item=`, `spot=`, `name=` (the spot's name), `key=` (what `setting set` takes), `title=`, `value=`
  (`set` for a secret), `kind=`, `section=`, `icon=` and `detail=`.
- A choice also has `options=` and `default=`, and a file `takes=`, the kinds it takes. With `--json`, both are lists.
- An action's key has `changeable=true` when people can change the action, and `turns=true` when it can share its key
  with other actions, which then run in turn.

</details>

<details>
<summary><code>setting change</code> — Runs the action of a setting.</summary>

## setting change

`openspot setting change [--spot <id>] <key>`

It runs in the panel, and can ask with a form.

- A `text` setting with the name of one of the spot's `[actions]` shows Choose… on its row, which runs this change. Its
  form opens as a sheet of the Hub window.
- `key.<action>` opens a page that records the action's shortcut, such as `openspot setting change key.standup`. People
  press the keys, so your spot needs no use for it.
- A form whose one field is a choice sends each tick at once, and Done closes it.
- `--spot` names another spot, and then it needs `spots`.

</details>

<details>
<summary><code>setting remove</code> — Removes a value, a secret too.</summary>

## setting remove

`openspot setting remove [--spot <id>] <key>`

For a place of a spot, such as `menubar`, it takes away your choice, so the spot shows there or not by its own default.

</details>

<details>
<summary><code>action add</code> — Adds or changes an action of your spot.</summary>

## action add

`openspot action add <id> [--title <words>] [--icon <icon>] [--value <text>] [--spot <spot>]`

People find the action, give it a shortcut and press it as they do one of `spot.toml`, and Openspot runs
`<program> <id>`. [Let people add actions](../act/add-actions.md) shows it at work.

- An `<id>` your spot has already, in `spot.toml` too, keeps what you don't name. So `--title` alone renames an action.
- Each press gets the action's `--value` as `input.openspot.value=`.
- A new action needs `--title`. A spot adds 100 at most.
- `--spot` names another spot, and then it needs `spots`.

</details>

<details>
<summary><code>action list</code> — Prints each action your spot has now.</summary>

## action list

`openspot action list [--spot <spot>]`

Each titled action is an item: its id, title, icon and value. `--spot` names another spot, and then it needs `spots`.

</details>

<details>
<summary><code>action remove</code> — Removes an action and its shortcut.</summary>

## action remove

`openspot action remove <id> [--spot <spot>]`

It removes an action of `spot.toml` too, and `openspot action add <id>` brings that one back. `--spot` names another
spot, and then it needs `spots`.

</details>

<details>
<summary><code>open</code> — Opens files, apps and links.</summary>

## open

`openspot open <target>... [--reveal]`

In a script, write plain `open`, as in Terminal:

```sh norun
open "$file"
open -R "$file"
open "https://example.com"
```

- A target is a file, a folder, an app or a link.
- `-R`, or `--reveal`, shows the files in Finder.
- It opens a pane of System Settings too, such as `x-apple.systempreferences:com.apple.Localization-Settings.extension`.
- A spot that reads people's things opens a link only with [`open`](spot-toml.md#uses) in its uses, or `network` for any
  site. Files, apps and System Settings need no use.
- Any other flag of the macOS command, such as `-a`, works where your spot may open a link. macOS then opens the file
  itself, so it must be one that your spot can read.
- [Paths](#paths) says what a path names.

</details>

<details>
<summary><code>file open</code> — The old name of <code>open</code>.</summary>

## file open

`openspot file open <target>... [--reveal]`

It's deprecated, and a later version removes it. Use [`open`](#open).

</details>

<details>
<summary><code>file read</code> — Prints the text of a file.</summary>

## file read

`openspot file read <path>`

[Paths](#paths) says what a path names. Its exit code says whether the file is there:

- `1` means that the file is missing.
- `6` means that Openspot can't read it, such as a folder, or a file that your spot or Openspot may not read. Treat only
  `1` as an empty file, so that you never write over one that is there.

</details>

<details>
<summary><code>file write</code> — Writes stdin as the whole file.</summary>

## file write

`openspot file write <path>`

The folder must be there already, except your data folder. [Paths](#paths) says where it can write.

- From JavaScript, call `await env.file.write(path, { stdin: text })`.

</details>

<details>
<summary><code>file remove</code> — Moves a file to the Trash.</summary>

## file remove

`openspot file remove <path> [--force]`

`--force` deletes the file instead. It removes no folder. [Paths](#paths) says where it can remove.

</details>

<details>
<summary><code>folder pick</code> — Prints the folder people pick.</summary>

## folder pick

`openspot folder pick`

It prints nothing after Cancel.

</details>

<details>
<summary><code>cache get</code> — Prints a kept value, filled when needed.</summary>

## cache get

`openspot cache get <name>`

When the value is missing or old, its filler runs: the word `openspot.cache.<name>`, in the background, one run at a
time. Nothing runs on a clock, so a cache that no one reads never fills.

</details>

<details>
<summary><code>cache age</code> — Prints the seconds since a value was kept.</summary>

## cache age

`openspot cache age <name>`

It prints nothing when the value isn't there.

</details>

<details>
<summary><code>cache set</code> — Keeps stdin as a value.</summary>

## cache set

`openspot cache set <name>`

When the value changed, Openspot asks your spot again for the panel's search, its open sheet, its card while the open
panel holds it, and the rows of its [`[item]` settings](spot-toml.md#item-the-rows-your-spot-gives).

- A spot keeps 16 MB at most.
- The cache lasts through a restart. Openspot may drop it from memory when the Mac runs low, and macOS may clear its
  folder.

</details>

<details>
<summary><code>timer add</code> — Runs an action of your spot at a time.</summary>

## timer add

`openspot timer add [--id <id>] <time> <action> [<name>=<value>...]`

The time is in ISO 8601, or `someday`. It prints the timer's id.
[Run once, at a time](../react/on-a-schedule.md#run-once-at-a-time) shows it at work.

- An add with the `--id` of a timer of your spot takes its place. An id is 1 to 64 letters, digits, `.`, `-` or `_`.
- A spot holds 1,000 timers at most, each with 4 KB of inputs at most.

</details>

<details>
<summary><code>timer list</code> — Prints each timer of your spot.</summary>

## timer list

`openspot timer list`

Each is an item: its id, its action as the title, its time in `at`, and each input as `input.<name>`.

</details>

<details>
<summary><code>timer remove</code> — Removes a timer.</summary>

## timer remove

`openspot timer remove <id>`

</details>

<details>
<summary><code>timeline add</code> — Adds an entry to your spot's timeline.</summary>

## timeline add

`openspot timeline add [<key>=<value>...]`

It prints the entry's id. The entry comes as words or as lines on stdin. [Keep a timeline](../remember/timeline.md)
shows it at work.

| Key                          | Holds                                                                                           |
| ---------------------------- | ----------------------------------------------------------------------------------------------- |
| `text=`, `url=`, `file=`     | The one value of the entry, with `file=` once for each file. Without one, it adds nothing.      |
| `title=`, `detail=`, `icon=` | What draws the entry.                                                                           |
| `app=`                       | The bundle ID of the app it came from.                                                          |
| `key=`                       | A name. An add with the same key moves that entry to the top with the new value.                |
| `tag=`                       | A tag, once for each tag.                                                                       |
| `at=`                        | A past time in ISO 8601, in place of now.                                                       |
| `picture=`                   | A picture of up to 25 MB, kept encrypted, which [`timeline picture`](#timeline-picture) prints. |
| `keep=`                      | How long the entry stays, such as `1h` or `90d`: 30 days by default.                            |

- A text that is a secret, such as an API key, a token, a card number, an IBAN or a private key, lasts an hour.
  `timeline list` prints it masked with `secret=true`, a search never finds it, and `timeline get` prints it whole.
- A [peek](../show/peek.md) on stdin after the value is kept with the entry, with a copy of each picture.
  [Who may call](spot-toml.md#who-may-call) says which buttons it keeps. By default, a peek over 8 KB fails, and the
  entry is kept without it.
- By default, a file of up to 25 MB on the disk of your home folder is kept as a copy, whose path `file=` then names. A
  larger file, a folder, or a file on another disk keeps only its path.
- The timeline holds 2 GB by default, and past that its oldest entries go first.
- Openspot encrypts each entry and its peek with a key in this Mac's Keychain. A long text and a kept file stay as they
  are, since spots read them by their path.

</details>

<details>
<summary><code>timeline get</code> — Prints the whole value of an entry.</summary>

## timeline get

`openspot timeline get <id>`

It prints the text, the link, or the path of each file on a line.

</details>

<details>
<summary><code>timeline list</code> — Prints each entry, newest first.</summary>

## timeline list

`openspot timeline list [--spot <id>] [--all] [--about <id>] [--within <age>] [--search <words>] [--order newest|oldest] [--after <id>] [--limit <n>]`

```sh
openspot timeline list --search "since:7d tag:work" --limit 5
```

| Flag                        | Does                                                                         |
| --------------------------- | ---------------------------------------------------------------------------- |
| `--within 1d`               | Keeps the entries of the last day.                                           |
| `--search cafe`             | Keeps the entries that hold each word, the best match first inside each day. |
| `--order oldest`            | Lists the oldest first, also with a search.                                  |
| `--limit 5`, `--after <id>` | Lists the first five, or the ones after that entry, for a next page.         |
| `--about <id>`              | Keeps the entries about a spot, as the word `spot:<id>` does.                |
| `--spot <id>`, `--all`      | Reads the timeline of another spot, or every timeline. Both need `spots`.    |

The words of `--search` take the place of flags:

| Word                                                    | Keeps                                                                                                                                             |
| ------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------- |
| `spot:notes`                                            | The entries of one spot.                                                                                                                          |
| `since:7d`, `since:today`                               | The entries of the age.                                                                                                                           |
| `sort:oldest`                                           | Every entry in that order.                                                                                                                        |
| `tag:work`, `-tag:work`                                 | The entries of a tag, or every entry without it.                                                                                                  |
| `is:session`                                            | The sessions, as `tag:session` does.                                                                                                              |
| `on:2026-11-26`, `on:2026-11-26-morning`, `on:2026-W48` | The entries of a day, a part of a day, or a week. The night starts at 0:00, the morning at 5:00, the afternoon at 12:00 and the evening at 17:00. |

- Each word is read as the start of its value while no space follows the last word. A word that can't be right yet is
  left out.
- Each item holds the entry's `kind`, `what` it holds, such as `3 lines`, `look`, the icon to show, `picture=true` when
  it has a picture, and its kept peek.
- By default, a text of more than 16 KB prints its first 16 KB.
- A failed run of a spot has the tag `failure`, and lists only under `tag:failure` or `spot:<id>` of its spot. A
  [session](commands-panel.md#session-open) lists only under `is:session`, `tag:session` or `spot:openspot`.
- While a spot that read a timeline has its sheet open, another spot's add to that timeline runs its `show` again.

</details>

<details>
<summary><code>timeline forget</code> — Takes an entry out.</summary>

## timeline forget

`openspot timeline forget <id>`

`timeline restore` brings it back.

</details>

<details>
<summary><code>timeline restore</code> — Brings back an entry within 10 minutes.</summary>

## timeline restore

`openspot timeline restore <id>`

</details>

<details>
<summary><code>timeline tag</code> — Adds a tag to an entry.</summary>

## timeline tag

`openspot timeline tag <id> <tag>`

A tag, such as `work`, only marks the entry for a search, so it ends with the others. `failure` and `session` are
Openspot's, and fail with exit code 2.

</details>

<details>
<summary><code>timeline untag</code> — Takes a tag away from an entry.</summary>

## timeline untag

`openspot timeline untag <id> <tag>`

`failure` and `session` fail as in `timeline tag`.

</details>

<details>
<summary><code>timeline pause</code> — Adds nothing to any timeline for a while.</summary>

## timeline pause

`openspot timeline pause <age>`

The age is such as `1h`. It covers every timeline.

</details>

<details>
<summary><code>timeline resume</code> — Ends a pause of the timeline.</summary>

## timeline resume

`openspot timeline resume`

</details>

<details>
<summary><code>timeline picture</code> — Prints or keeps the picture of an entry.</summary>

## timeline picture

`openspot timeline picture <id> [file | -] [--add]`

It writes the picture to the file, or to stdout with `-`. `--add` keeps the picture on stdin with an entry of your own
spot instead, such as one that `openspot screen shot window:front -` printed.

</details>

<details>
<summary><code>timeline open</code> — Opens the Timeline window.</summary>

## timeline open

`openspot timeline open [--spot <id>]`

It shows what your spots kept over the last week, newest first, with a preview of each. `--spot` shows only that spot's
entries, as `⌘Y` on its card does.

</details>

<details>
<summary><code>timeline lock</code> — Locks the timeline until Touch ID unlocks it.</summary>

## timeline lock

`openspot timeline lock`

It locks every timeline at once. Then `timeline list` and `timeline get` fail with exit code 3, and `timeline add` still
adds. Openspot also locks it at launch and after 15 minutes with no read. A sheet can show a row whose Return runs
`timeline unlock`; see [Handle a locked Timeline](../remember/timeline.md#handle-a-locked-timeline).

</details>

<details>
<summary><code>timeline unlock</code> — Unlocks the timeline with Touch ID.</summary>

## timeline unlock

`openspot timeline unlock`

It asks for Touch ID or your login password, and unlocks every timeline for 15 minutes from its last read. Each sheet
that reads a timeline shows again.

</details>

<details>
<summary><code>timeline delete</code> — Deletes the newest entries for good.</summary>

## timeline delete

`openspot timeline delete <age> [--spot <id>]`

It deletes each entry newer than the age, such as `15m`, with its files, and prints how many went. `--spot` deletes only
the entries of one spot.

</details>

<details>
<summary><code>channel list</code> — Lists your channels.</summary>

## channel list

`openspot channel list`

Each is an item, whose id is its address, with `title`, `web`, the address to send to, and `keep`, how many seconds a
message waits. A spot sees only the channels that people picked for it.

</details>

<details>
<summary><code>channel add</code> — Adds a channel.</summary>

## channel add

`openspot channel add <name> [--keep <age>]`

It makes the channel on the server and prints it as `channel list` does. `--keep` takes 1 minute to 7 days, such as
`10m`. Without it, a message waits for a day.

A spot can run it only when people press its button, and only with a `[channel]` setting. The new channel is then picked in
that setting.

</details>

<details>
<summary><code>channel remove</code> — Removes a channel.</summary>

## channel remove

`openspot channel remove <channel>`

Its address stops, what waits there goes, and each spot that took it loses it.

</details>

<details>
<summary><code>channel answer</code> — Answers a message.</summary>

## channel answer

`openspot channel answer <message> [--version <version>] [--text <words>] [--quiet]`

The sender gets the text, or stdin without `--text`. [Answer a message](../connect/channels.md#answer-a-message) shows
it at work.

- A spot answers only a message of a channel that people picked for it.
- `--version` is the `input.openspot.version` of the words you answer, so an answer to earlier words fails.
- When the message has an answer, changed or is gone, it says why and ends with code 1. Otherwise Openspot keeps the
  answer and sends it until it arrives, also after a restart.
- When the answer comes too late, a notification says so, except with `--quiet`.

</details>
