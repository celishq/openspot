# The panel and the app

These commands drive the panel, its search and its sessions, and the app with its updates, themes and account:

```sh
openspot panel open
openspot panel state
openspot app status
```

| Command | What it does |
| --- | --- |
| [`panel open`](#panel-open) | Opens the panel. |
| [`panel close`](#panel-close) | Closes the panel. |
| [`panel reset`](#panel-reset) | Puts the panel back in the middle. |
| [`panel type`](#panel-type) | Types text into the field. |
| [`panel key`](#panel-key) | Presses keys as the keyboard does. |
| [`panel press`](#panel-press) | Presses a part of the open sheet. |
| [`panel state`](#panel-state) | Prints what the panel shows. |
| [`panel wait`](#panel-wait) | Waits until the panel shows each fact. |
| [`panel edit`](#panel-edit) | Opens the Hub. |
| [`panel list`](#panel-list) | Lists your spots, on and off the panel. |
| [`panel top`](#panel-top) | Puts a spot first on the panel. |
| [`panel off`](#panel-off) | Takes a spot off the panel. |
| [`search list`](#search-list) | Lists the spots that join the search. |
| [`search order`](#search-order) | Puts the items of spots first. |
| [`search on`](#search-on) | Puts a spot back in the search. |
| [`search off`](#search-off) | Keeps a spot out of the search. |
| [`search hide`](#search-hide) | Keeps one item out of the search. |
| [`search unhide`](#search-unhide) | Puts a hidden item back in the search. |
| [`search hidden`](#search-hidden) | Lists the items hidden from the search. |
| [`session open`](#session-open) | Opens the session of a timeline entry again. |
| [`session back`](#session-back) | Goes to the session before. |
| [`session forward`](#session-forward) | Goes to the session after. |
| [`app status`](#app-status) | Prints the state of the app. |
| [`app settings`](#app-settings) | Opens the Hub at a place. |
| [`app quit`](#app-quit) | Ends the running app. |
| [`app restart`](#app-restart) | Ends the app and starts it again. |
| [`state forget`](#state-forget) | Makes the next start a first start. |
| [`state backup`](#state-backup) | Writes a backup of Openspot. |
| [`state backups`](#state-backups) | Lists the backups in a folder. |
| [`state restore`](#state-restore) | Replaces Openspot's state with a backup. |
| [`update check`](#update-check) | Asks for a new version now. |
| [`update install`](#update-install) | Restarts the app into its update. |
| [`theme list`](#theme-list) | Lists each theme with its colours. |
| [`theme use`](#theme-use) | Draws Openspot with a theme. |
| [`theme new`](#theme-new) | Makes a theme from the built-in one. |
| [`theme duplicate`](#theme-duplicate) | Copies a theme and uses the copy. |
| [`theme rename`](#theme-rename) | Renames a theme. |
| [`theme delete`](#theme-delete) | Moves a theme to the Trash. |
| [`theme open`](#theme-open) | Opens a theme's file in the editor. |
| [`theme reload`](#theme-reload) | Reads the theme in use again. |
| [`account show`](#account-show) | Prints the public facts of the account. |
| [`account new`](#account-new) | Makes the account key with a handle. |
| [`account sign-out`](#account-sign-out) | Removes the account key from this Mac. |
| [`account sync`](#account-sync) | Keeps the account key in iCloud, or not. |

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

`openspot panel edit [--tab <tab>]`

Opens the Hub, where you pin your spots to the panel and take them off, at the tab you left it on, or at the tab that
`--tab` names: `settings`, `spots` or `store`. Fails in a read.

### panel list

`openspot panel list [--json]`

Prints each of your spots, the ones off the panel first, with `panel=true` or `panel=false`.

### panel top

`openspot panel top <id> [--select]`

Puts a spot of yours at the top of the panel. Fails in a read.

- The other spots move along after it, and the ones that no longer fit go off the panel.
- `--select` also clears the search and selects its card.

### panel off

`openspot panel off <id>`

Takes a spot of yours off the panel. It stays in the Hub and in search. Fails in a read.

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


## Openspot

### app status

`openspot app status [--json]`

Prints the state of the app as one block: `version`, `panel-key`, `fix-key`, `slow`, `login`, `link`, `update`,
`calls` and `firstLaunch`.

### app settings

`openspot app settings [--at <where>]`

Opens the Hub at General under Installed, or at a place when one is given. Fails in a read.

- A place is `access`, `access/<id>`, `spot/<id>`, `row/<spot>/<key>`, `attention`, `general`, `keys`, `look`,
  `account`, `context-menu`, `developer` or `search/<words>`.

### app quit

`openspot app quit`

Ends the running app. Needs `app`. Fails in a read.

### app restart

`openspot app restart`

Ends the running app and starts it again. Needs `app`. Fails in a read.

- A guided grant at a step that needs the start, such as Screen Recording, opens again at that step.

### state forget

`openspot state forget`

Moves the settings, spots, data and caches of Openspot to the Trash, removes its account key and the secrets of its
spots from the Keychain, then quits, so its next start is a first start. Fails in a read.

<details>
<summary>Details</summary>

- The app stays.
- It asks for Touch ID or your password first.
- Only you, in Terminal, and Openspot's own spots can run it.

</details>

### state backup

`openspot state backup <folder> [--keep <count>]`

Writes a backup of the settings, spots and data of Openspot into the folder, and prints its path. Needs `app`. Fails in
a read.

<details>
<summary>Details</summary>

- With `--keep`, it then moves all but the newest backups of the folder to the Trash.
- The backup leaves out the secrets, the clipboard history and the logs.
- Only you, in Terminal, and Openspot's own spots can run it.

</details>

### state backups

`openspot state backups <folder> [--json]`

Prints an item for each backup in the folder, newest first: its `path`, when it was `made`, its `version` and its `mac`.

### state restore

`openspot state restore <backup>`

Replaces the settings, spots and data of Openspot with those of a backup, then starts again. Needs `app`. Fails in a
read.

<details>
<summary>Details</summary>

- What it replaces goes to the Trash.
- It asks for Touch ID or your password first.
- It refuses a backup of a newer Openspot.
- Only you, in Terminal, and Openspot's own spots can run it.

</details>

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
