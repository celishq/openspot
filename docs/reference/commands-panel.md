# The panel and the app

These commands drive the panel, its search and its sessions, and the app with its updates, themes, setups and account:

```sh
openspot panel open
openspot panel state
openspot app status
```

| Noun      | Does                                     |
| --------- | ---------------------------------------- |
| `panel`   | Opens, drives and arranges the panel.    |
| `search`  | Chooses what joins the search.           |
| `desktop` | Puts cards on your desktop.              |
| `alias`   | Keeps your words for what you open.      |
| `session` | Moves between sessions.                  |
| `app`     | Quits, restarts and shows Openspot.      |
| `state`   | Backs up, restores and forgets Openspot. |
| `update`  | Checks for and installs updates.         |
| `theme`   | Makes, changes and uses themes.          |
| `setup`   | Makes, changes and switches setups.      |
| `account` | Makes and shows your account.            |

## What each command needs

| Command             | Use       | In a read | Who      |
| ------------------- | --------- | --------- | -------- |
| `panel open`        | `app`     | Fails     | Any spot |
| `panel close`       | `app`     | Fails     | Any spot |
| `panel reset`       | `app`     | Fails     | Any spot |
| `panel type`        | `app`     | Fails     | Any spot |
| `panel key`         | `app`     | Fails     | Any spot |
| `panel press`       | `app`     | Fails     | Any spot |
| `panel state`       | None      | Works     | Any spot |
| `panel wait`        | None      | Works     | Any spot |
| `panel edit`        | None      | Fails     | Any spot |
| `panel list`        | None      | Works     | Any spot |
| `panel top`         | None      | Fails     | Any spot |
| `panel off`         | None      | Fails     | Any spot |
| `search list`       | None      | Works     | Any spot |
| `search order`      | None      | Fails     | Any spot |
| `search on`         | None      | Fails     | Any spot |
| `search off`        | None      | Fails     | Any spot |
| `search hide`       | None      | Fails     | Any spot |
| `search unhide`     | None      | Fails     | Any spot |
| `search hidden`     | None      | Works     | Any spot |
| `desktop list`      | None      | Works     | Any spot |
| `desktop on`        | `app`     | Fails     | Any spot |
| `desktop off`       | `app`     | Fails     | Any spot |
| `alias list`        | `app`     | Works     | Any spot |
| `alias add`         | `app`     | Fails     | Any spot |
| `alias remove`      | `app`     | Fails     | Any spot |
| `session open`      | None      | Fails     | Any spot |
| `session back`      | None      | Fails     | Any spot |
| `session forward`   | None      | Fails     | Any spot |
| `app status`        | None      | Works     | Any spot |
| `app settings`      | None      | Fails     | Any spot |
| `app quit`          | `app`     | Fails     | Any spot |
| `app restart`       | `app`     | Fails     | Any spot |
| `state forget`      | `account` | Fails     | You      |
| `state backup`      | `app`     | Fails     | You      |
| `state backups`     | None      | Works     | Any spot |
| `state restore`     | `app`     | Fails     | You      |
| `update check`      | `app`     | Fails     | Any spot |
| `update install`    | `app`     | Fails     | Any spot |
| `theme list`        | None      | Works     | Any spot |
| `theme use`         | `app`     | Fails     | Any spot |
| `theme new`         | `app`     | Fails     | Any spot |
| `theme duplicate`   | `app`     | Fails     | Any spot |
| `theme rename`      | `app`     | Fails     | Any spot |
| `theme delete`      | `app`     | Fails     | Any spot |
| `theme open`        | `app`     | Fails     | Any spot |
| `theme reload`      | `app`     | Fails     | Any spot |
| `setup list`        | `app`     | Works     | Any spot |
| `setup use`         | `app`     | Fails     | Any spot |
| `setup new`         | `app`     | Fails     | Any spot |
| `setup rename`      | `app`     | Fails     | Any spot |
| `setup delete`      | `app`     | Fails     | Any spot |
| `setup clean`       | `app`     | Fails     | Any spot |
| `setup share`       | `app`     | Dry run   | You      |
| `account show`      | None      | Works     | Any spot |
| `account new`       | `account` | Fails     | Openspot |
| `account sign-out`  | `account` | Fails     | Openspot |
| `account sync`      | `account` | Fails     | Openspot |
| `account authorize` | `network` | Works     | Any spot |

## The panel

<details>
<summary><code>panel open</code> — Opens the panel.</summary>

### panel open

`openspot panel open`

</details>

<details>
<summary><code>panel close</code> — Closes the panel.</summary>

### panel close

`openspot panel close`

</details>

<details>
<summary><code>panel reset</code> — Puts the panel back in the middle of the screen.</summary>

### panel reset

`openspot panel reset`

It opens there until you drag it again.

</details>

<details>
<summary><code>panel type</code> — Types text into the field.</summary>

### panel type

`openspot panel type <text> [--pace <ms>] [--clear]`

It types one character at a time, after the text the field holds.

- `--pace` is the milliseconds between characters, 80 by default.
- `--clear` types it in place of the text the field holds.

</details>

<details>
<summary><code>panel key</code> — Presses keys as the keyboard does.</summary>

### panel key

`openspot panel key <key>...`

A key is such as `return`, `escape`, `tab`, `up`, `down`, `cmd+k` or `shift+cmd+[`. The modifiers are `cmd` and `shift`.

</details>

<details>
<summary><code>panel press</code> — Presses a part of the open sheet.</summary>

### panel press

`openspot panel press <part>`

`<part>` is its id, such as that of a button.

</details>

<details>
<summary><code>panel state</code> — Prints what the panel shows.</summary>

### panel state

`openspot panel state [--json]`

The keys are `open=`, `text=`, `sheet=`, `route=`, `selected=`, `menu=`, `chips=` and `moving=`.

</details>

<details>
<summary><code>panel wait</code> — Waits until the panel shows each fact.</summary>

### panel wait

`openspot panel wait <key>=<value>... [--within <age>]`

The facts are those of `panel state`. It waits for 10 seconds or the age of `--within`, and fails with the first fact it
missed. Each other `panel` call returns once its change is applied, so a script needs no pause between them.

</details>

<details>
<summary><code>panel edit</code> — Opens the Hub.</summary>

### panel edit

`openspot panel edit [--tab <tab>]`

`--tab` names its tab: `settings`, `spots` or `store`. Without it, the Hub opens at the tab you left it on.

</details>

<details>
<summary><code>panel list</code> — Lists your spots, on and off the panel.</summary>

### panel list

`openspot panel list [--json]`

The ones off the panel come first. Each has `panel=true` or `panel=false`.

</details>

<details>
<summary><code>panel top</code> — Puts a spot first on the panel.</summary>

### panel top

`openspot panel top <id> [--select]`

The other spots move along after it, and the panel grows by a row when they need one, up to 14 rows. A full panel
takes no other spot, and the command fails. `--select` also clears the search and selects its card.

</details>

<details>
<summary><code>panel off</code> — Takes a spot off the panel.</summary>

### panel off

`openspot panel off <id>`

It stays in the Hub and in search.

</details>

<details>
<summary><code>search list</code> — Lists the spots that join the search.</summary>

### search list

`openspot search list [--json]`

They come in the search's order, each with `search=true` or `search=false`.

</details>

<details>
<summary><code>search order</code> — Puts the items of spots first.</summary>

### search order

`openspot search order <id>...`

They come first in the order you give.

</details>

<details>
<summary><code>search on</code> — Puts a spot back in the search.</summary>

### search on

`openspot search on <id>`

Its items come back too.

</details>

<details>
<summary><code>search off</code> — Keeps a spot out of the search.</summary>

### search off

`openspot search off <id>`

Its items stay out too.

</details>

<details>
<summary><code>search hide</code> — Keeps one item out of the search.</summary>

### search hide

`openspot search hide <id> <run>`

The item stays in the spot's own list.

</details>

<details>
<summary><code>search unhide</code> — Puts a hidden item back in the search.</summary>

### search unhide

`openspot search unhide <id> <run>`

</details>

<details>
<summary><code>search hidden</code> — Lists the items hidden from the search.</summary>

### search hidden

`openspot search hidden [--json]`

Each has its spot and title.

</details>

<details>
<summary><code>desktop list</code> — Lists the spots that can be on your desktop.</summary>

### desktop list

`openspot desktop list [--json]`

They're the spots with a card. Each has `desktop=true` or `desktop=false`, and `front=true` when its card is in front of
your windows.

</details>

<details>
<summary><code>desktop on</code> — Puts a card on your desktop.</summary>

### desktop on

`openspot desktop on <id> [--front]`

The card is behind your windows, or in front of them with `--front`. Run it again to change that. The panel stays as it is.

</details>

<details>
<summary><code>desktop off</code> — Takes a card off your desktop.</summary>

### desktop off

`openspot desktop off <id>`

Openspot remembers its place and size for the next time.

</details>

<details>
<summary><code>alias list</code> — Lists your aliases.</summary>

### alias list

`openspot alias list [--json]`

Each is an `item`, with the `spot` and the `run` it opens, and `found=false` when search doesn't show that.

</details>

<details>
<summary><code>alias add</code> — Gives a spot or an item an alias.</summary>

### alias add

`openspot alias add <word> <id> [run]`

The word puts the spot, or with `run` one item of it, first in the panel's search.

- It starts with a letter and holds letters, digits, `-`, `_` or `.`. Capitals don't matter.
- A word that opens something else moves, and the command prints what it opened before.
- A spot or an item has one alias, so a new one takes the place of the old one.

</details>

<details>
<summary><code>alias remove</code> — Removes an alias.</summary>

### alias remove

`openspot alias remove <word>`

What it opened stays.

</details>

<details>
<summary><code>session open</code> — Opens the session of a timeline entry again.</summary>

### session open

`openspot session open <id>`

It opens as it was: its sheets, the sheet it showed and its text. It asks the spot again and runs no action.

`openspot timeline list --all --search is:session` prints the sessions. Each entry has the tag `session`,
`action=session open <id>`, so a press on its item opens it again, and these keys:

| Key             | Holds                   |
| --------------- | ----------------------- |
| `session.spot`  | Its spot.               |
| `session.route` | The sheet it showed.    |
| `session.steps` | The sheets of its flow. |
| `session.text`  | What people typed.      |

</details>

<details>
<summary><code>session back</code> — Goes to the session before.</summary>

### session back

`openspot session back [steps]`

`⇧⌘[` does the same.

</details>

<details>
<summary><code>session forward</code> — Goes to the session after.</summary>

### session forward

`openspot session forward [steps]`

`⇧⌘]` does the same. Past the newest session, it goes to the panel.

</details>

## Openspot

<details>
<summary><code>app status</code> — Prints the state of the app.</summary>

### app status

`openspot app status [--json]`

The block has `version`, `macos`, the version of macOS, `model`, the model of the Mac, `panel-key`, `fix-key`, `slow`,
`login`, `link`, `agent-access`, `update`, `calls` and `firstLaunch`.

</details>

<details>
<summary><code>app settings</code> — Opens the Hub at a place.</summary>

### app settings

`openspot app settings [--at <where>]`

Without `--at`, it opens at General under Installed. A place is `access`, `access/<id>`, `spot/<id>`,
`row/<spot>/<key>`, `add/<spot>/<key>`, the form that adds an item to a list setting, `attention`, `general`,
`notifications`, `keys`, `look`, `account`, `context-menu`, `channels`, `agents`, `developer` or `search/<words>`.

</details>

<details>
<summary><code>app quit</code> — Ends Openspot, or asks another app to quit.</summary>

### app quit

`openspot app quit [app]`

With another app, it does what [`apps quit`](commands-mac.md#apps-quit) does, and needs `apps`, not `app`.

</details>

<details>
<summary><code>app restart</code> — Ends the app and starts it again.</summary>

### app restart

`openspot app restart`

A guided grant at a step that needs the restart, such as Screen Recording, opens again at that step.

</details>

<details>
<summary><code>state forget</code> — Makes the next start a first start.</summary>

### state forget

`openspot state forget`

It asks for Touch ID or your password. Then it moves the settings, spots, data and caches of Openspot to the Trash,
removes its account key and the secrets of its spots from the Keychain, and quits. The app stays.

</details>

<details>
<summary><code>state backup</code> — Writes a backup of Openspot.</summary>

### state backup

`openspot state backup <folder> [--keep <count>]`

It writes the settings, spots and data into the folder, and prints the path of the backup.

- `--keep` then moves all but the newest backups of the folder to the Trash.
- The backup leaves out the secrets, the clipboard history and the logs.

</details>

<details>
<summary><code>state backups</code> — Lists the backups in a folder.</summary>

### state backups

`openspot state backups <folder> [--json]`

They come newest first, each with its `path`, when it was `made`, its `version` and its `mac`.

</details>

<details>
<summary><code>state restore</code> — Replaces Openspot's state with a backup.</summary>

### state restore

`openspot state restore <backup>`

It asks for Touch ID or your password. Then it replaces the settings, spots and data, moves the old ones to the Trash,
and starts Openspot again. It refuses a backup of a newer Openspot.

</details>

<details>
<summary><code>update check</code> — Asks for a new version now.</summary>

### update check

`openspot update check`

</details>

<details>
<summary><code>update install</code> — Restarts the app into its update.</summary>

### update install

`openspot update install`

It downloads the update first when Update automatically is off.

</details>

<details>
<summary><code>theme list</code> — Lists each theme with its colours.</summary>

### theme list

`openspot theme list [--json]`

Each is an `item=<name>` record. `builtin=true` and `used=true` mark the built-in theme and the one in use. The colours
are `dark.background=`, `dark.ink=`, `dark.accent=`, and the same of `light`.

</details>

<details>
<summary><code>theme use</code> — Draws Openspot with a theme.</summary>

### theme use

`openspot theme use <name>`

</details>

<details>
<summary><code>theme new</code> — Makes a theme from the built-in one.</summary>

### theme new

`openspot theme new`

Openspot then uses it.

</details>

<details>
<summary><code>theme duplicate</code> — Copies a theme and uses the copy.</summary>

### theme duplicate

`openspot theme duplicate [name]`

It copies the theme in use, or the named one.

</details>

<details>
<summary><code>theme rename</code> — Renames a theme.</summary>

### theme rename

`openspot theme rename <name> <new name>`

</details>

<details>
<summary><code>theme delete</code> — Moves a theme to the Trash.</summary>

### theme delete

`openspot theme delete <name>`

Deleting the one in use switches to the built-in one.

</details>

<details>
<summary><code>theme open</code> — Opens a theme's file in the editor.</summary>

### theme open

`openspot theme open [name]`

It takes the theme in use, or the named one. A built-in theme can't change, so it opens a copy, which Openspot then
uses.

</details>

<details>
<summary><code>theme reload</code> — Reads the file of the theme in use again.</summary>

### theme reload

`openspot theme reload`

</details>

<details>
<summary><code>setup list</code> — Lists each setup.</summary>

### setup list

`openspot setup list [--json]`

`used=true` marks the one in use, and `missing=<spot>` names each spot of its panel that isn't on this Mac.

</details>

<details>
<summary><code>setup use</code> — Switches to a setup.</summary>

### setup use

`openspot setup use <name> [--yes]`

It brings the setup's spots, their settings and secrets, and its theme.

- A spot that isn't in the setup is off. A spot whose settings differ starts again with an empty cache.
- It fails when a spot that the switch stops is running. `--yes` switches anyway.

</details>

<details>
<summary><code>setup new</code> — Makes a setup and switches to it.</summary>

### setup new

`openspot setup new <name> [--empty] [--yes]`

It copies the setup in use, or with `--empty` starts with none of the spots you added. `--yes` works as in `setup use`.

</details>

<details>
<summary><code>setup rename</code> — Renames a setup.</summary>

### setup rename

`openspot setup rename <name> <new name>`

</details>

<details>
<summary><code>setup delete</code> — Moves a setup to the Trash.</summary>

### setup delete

`openspot setup delete <name>`

The one in use can't go, so switch to another first. With only the one in use left, there are no setups again, and your
panel stays as it is.

</details>

<details>
<summary><code>setup clean</code> — Removes the missing spots from a setup.</summary>

### setup clean

`openspot setup clean <name>`

A spot is missing when it isn't on this Mac.

</details>

<details>
<summary><code>setup share</code> — Writes a setup to a file you can send.</summary>

### setup share

`openspot setup share <name> [file] [--without <spot>]... [--dry-run]`

It writes the setup and its spots, signed by you, to a `.setup` file, which [`spot add`](commands-spots.md#spot-add)
adds on another Mac.

- `file` is a path or a folder. Without it, it writes `<name>.setup` in the current folder. It never replaces a file.
- `--without` leaves a spot out, and `--dry-run` only prints an `item=<id>` record for each spot that the file would
  hold.
- The file leaves out setting values, secrets and what the spots keep.

</details>

<details>
<summary><code>account show</code> — Prints the public facts of the account.</summary>

### account show

`openspot account show [--json]`

The account signs what you share. The keys are `signedIn`, `id`, the account ID, `npub`, `handle`, `since`, `claimed`,
`backedUp` and `sync`.

</details>

<details>
<summary><code>account new</code> — Makes the account key with a handle.</summary>

### account new

`openspot account new <handle>`

The handle is such as `tony` or `tony@openspot.sh`. It prints the account's record, and claims the handle on the first
registry. A handle that the registry can't claim now stays unclaimed, and Openspot claims it at its next launch.

</details>

<details>
<summary><code>account sign-out</code> — Removes the account key from this Mac.</summary>

### account sign-out

`openspot account sign-out`

It also removes the key from iCloud Keychain when it's kept there.

</details>

<details>
<summary><code>account sync</code> — Keeps the account key in iCloud, or not.</summary>

### account sync

`openspot account sync <on|off>`

`on` keeps the key in iCloud Keychain, and `off` only on this Mac.

</details>

<details>
<summary><code>account authorize</code> — Prints the header that signs one request as your account.</summary>

### account authorize

`openspot account authorize [--method <method>] [--body <file>] <url>`

It prints the `Authorization` header for an `https` link, a
[NIP-98](https://github.com/nostr-protocol/nips/blob/master/98.md) event. Give it the method and the body that you send.
`--body -` reads the body from stdin.

```sh norun
curl -H "Authorization: $(openspot account authorize --method POST --body q.sql https://usage.example.com/sql)" \
  --data-binary @q.sql https://usage.example.com/sql
```

- A spot gets it only for a site that its [`[uses.network]`](spot-toml.md#usesnetwork) gives `authorize = true`. In
  Terminal, it signs to any host. Neither asks first.
- The event's `account` tag holds the events of your [account's chain](spot-file.md#proof-records), oldest first, so a
  server still knows you after you replace your key.

</details>
