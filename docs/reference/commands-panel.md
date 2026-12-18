# The panel and the app

These commands drive the panel, its search and its sessions, and the app with its updates, themes and account:

```sh
openspot panel open
openspot panel state
openspot app status
```

| Noun      | Does                                     |
| --------- | ---------------------------------------- |
| `panel`   | Opens, drives and arranges the panel.    |
| `search`  | Chooses what joins the search.           |
| `session` | Moves between sessions.                  |
| `app`     | Reads, quits and restarts the app.       |
| `state`   | Backs up, restores and forgets Openspot. |
| `update`  | Checks for and installs updates.         |
| `theme`   | Makes, changes and uses themes.          |
| `skin`    | Dresses Openspot in a skin or a look.    |
| `account` | Makes and shows your account.            |

## The panel

<details>
<summary><code>panel open</code> — Opens the panel.</summary>

### panel open

`openspot panel open`

Needs `app`. Fails in a read. Any spot can run it.

Opens the panel, as its key does.

</details>

<details>
<summary><code>panel close</code> — Closes the panel.</summary>

### panel close

`openspot panel close`

Needs `app`. Fails in a read. Any spot can run it.

Closes the panel.

</details>

<details>
<summary><code>panel reset</code> — Puts the panel back in the middle.</summary>

### panel reset

`openspot panel reset`

Needs `app`. Fails in a read. Any spot can run it.

Puts the panel back in the middle of the screen, where it opens until you drag it again.

</details>

<details>
<summary><code>panel type</code> — Types text into the field.</summary>

### panel type

`openspot panel type <text> [--pace <ms>] [--clear]`

Needs `app`. Fails in a read. Any spot can run it.

Types the text into the field one character at a time, after the text the field holds.

- `--pace` sets the milliseconds between characters, 80 by default.
- `--clear` types it in place of the text the field holds.

</details>

<details>
<summary><code>panel key</code> — Presses keys as the keyboard does.</summary>

### panel key

`openspot panel key <key>...`

Needs `app`. Fails in a read. Any spot can run it.

Presses each key as the keyboard does, such as `return`, `escape`, `tab`, `up`, `down`, `cmd+k` or `shift+cmd+[`.

</details>

<details>
<summary><code>panel press</code> — Presses a part of the open sheet.</summary>

### panel press

`openspot panel press <part>`

Needs `app`. Fails in a read. Any spot can run it.

Presses a part of the open sheet by its id, such as a button.

</details>

<details>
<summary><code>panel state</code> — Prints what the panel shows.</summary>

### panel state

`openspot panel state [--json]`

Needs no use. Works in a read. Any spot can run it.

Prints what the panel shows: `open=`, `text=`, `sheet=`, `route=`, `selected=`, `menu=`, `chips=` and `moving=`.

</details>

<details>
<summary><code>panel wait</code> — Waits until the panel shows each fact.</summary>

### panel wait

`openspot panel wait <key>=<value>... [--within <age>]`

Needs no use. Works in a read. Any spot can run it.

Waits until `panel state` shows each fact, for 10 s or the age of `--within`, and fails with the first fact it missed.

- Each other `panel` call returns once its change is applied, so a script needs no pause between them.

</details>

<details>
<summary><code>panel edit</code> — Opens the Hub.</summary>

### panel edit

`openspot panel edit [--tab <tab>]`

Needs no use. Fails in a read. Any spot can run it.

Opens the Hub, where you pin your spots to the panel and take them off, at the tab you left it on, or at the tab that
`--tab` names: `settings`, `spots` or `store`.

</details>

<details>
<summary><code>panel list</code> — Lists your spots, on and off the panel.</summary>

### panel list

`openspot panel list [--json]`

Needs no use. Works in a read. Any spot can run it.

Prints each of your spots, the ones off the panel first, with `panel=true` or `panel=false`.

</details>

<details>
<summary><code>panel top</code> — Puts a spot first on the panel.</summary>

### panel top

`openspot panel top <id> [--select]`

Needs no use. Fails in a read. Any spot can run it.

Puts a spot of yours at the top of the panel.

- The other spots move along after it, and the ones that no longer fit go off the panel.
- `--select` also clears the search and selects its card.

</details>

<details>
<summary><code>panel off</code> — Takes a spot off the panel.</summary>

### panel off

`openspot panel off <id>`

Needs no use. Fails in a read. Any spot can run it.

Takes a spot of yours off the panel. It stays in the Hub and in search.

</details>

<details>
<summary><code>search list</code> — Lists the spots that join the search.</summary>

### search list

`openspot search list [--json]`

Needs no use. Works in a read. Any spot can run it.

Prints each spot whose items join the panel's search, in the search's order, with `search=true` or `search=false`.

</details>

<details>
<summary><code>search order</code> — Puts the items of spots first.</summary>

### search order

`openspot search order <id>...`

Needs no use. Fails in a read. Any spot can run it.

Puts the items of these spots first in the panel's search, in this order.

</details>

<details>
<summary><code>search on</code> — Puts a spot back in the search.</summary>

### search on

`openspot search on <id>`

Needs no use. Fails in a read. Any spot can run it.

Puts a spot and its items back in the panel's search.

</details>

<details>
<summary><code>search off</code> — Keeps a spot out of the search.</summary>

### search off

`openspot search off <id>`

Needs no use. Fails in a read. Any spot can run it.

Keeps a spot and its items out of the panel's search.

</details>

<details>
<summary><code>search hide</code> — Keeps one item out of the search.</summary>

### search hide

`openspot search hide <id> <run>`

Needs no use. Fails in a read. Any spot can run it.

Keeps one item of a spot out of the panel's search. The item stays in the spot's own list.

</details>

<details>
<summary><code>search unhide</code> — Puts a hidden item back in the search.</summary>

### search unhide

`openspot search unhide <id> <run>`

Needs no use. Fails in a read. Any spot can run it.

Puts an item hidden from the panel's search back in it.

</details>

<details>
<summary><code>search hidden</code> — Lists the items hidden from the search.</summary>

### search hidden

`openspot search hidden [--json]`

Needs no use. Works in a read. Any spot can run it.

Prints each item hidden from the panel's search, with its spot and title.

</details>

<details>
<summary><code>session open</code> — Opens the session of a timeline entry again.</summary>

### session open

`openspot session open <id>`

Needs no use. Fails in a read. Any spot can run it.

Opens again the session of a timeline entry as it was: its sheets, the sheet it showed and its text.

- It asks the spot again and runs no action.

</details>

<details>
<summary><code>session back</code> — Goes to the session before.</summary>

### session back

`openspot session back [steps]`

Needs no use. Fails in a read. Any spot can run it.

Goes to the session before, as `⇧⌘[` does.

</details>

<details>
<summary><code>session forward</code> — Goes to the session after.</summary>

### session forward

`openspot session forward [steps]`

Needs no use. Fails in a read. Any spot can run it.

Goes to the session after, as `⇧⌘]` does, and past the newest one to the panel.

</details>

## Openspot

<details>
<summary><code>app status</code> — Prints the state of the app.</summary>

### app status

`openspot app status [--json]`

Needs no use. Works in a read. Any spot can run it.

Prints the state of the app as one block: `version`, `macos`, the version of macOS, `model`, the model of the Mac, `panel-key`, `fix-key`, `slow`, `login`, `link`, `update`,
`calls` and `firstLaunch`.

</details>

<details>
<summary><code>app settings</code> — Opens the Hub at a place.</summary>

### app settings

`openspot app settings [--at <where>]`

Needs no use. Fails in a read. Any spot can run it.

Opens the Hub at General under Installed, or at a place when one is given.

- A place is `access`, `access/<id>`, `spot/<id>`, `row/<spot>/<key>`, `attention`, `general`, `keys`, `look`,
  `account`, `context-menu`, `developer` or `search/<words>`.

</details>

<details>
<summary><code>app quit</code> — Ends Openspot, or asks another app to quit.</summary>

### app quit

`openspot app quit [app]`

Needs `app`. Fails in a read. Any spot can run it.

Ends Openspot.

- With another app, it asks that app to quit instead, and needs `apps`, not `app`. The app can still ask
  people to save, or stay open.
- It doesn't wait for the app to end, and does nothing when the app isn't open.

</details>

<details>
<summary><code>app restart</code> — Ends the app and starts it again.</summary>

### app restart

`openspot app restart`

Needs `app`. Fails in a read. Any spot can run it.

Ends the running app and starts it again.

- A guided grant at a step that needs the start, such as Screen Recording, opens again at that step.

</details>

<details>
<summary><code>state forget</code> — Makes the next start a first start.</summary>

### state forget

`openspot state forget`

Needs `account`. Fails in a read. Only you can run it.

Moves the settings, spots, data and caches of Openspot to the Trash, removes its account key and the secrets of its
spots from the Keychain, then quits, so its next start is a first start.

- The app stays.
- It asks for Touch ID or your password first.
- Only you, in Terminal, and Openspot's own spots can run it.

</details>

<details>
<summary><code>state backup</code> — Writes a backup of Openspot.</summary>

### state backup

`openspot state backup <folder> [--keep <count>]`

Needs `app`. Fails in a read. Only you can run it.

Writes a backup of the settings, spots and data of Openspot into the folder, and prints its path.

- With `--keep`, it then moves all but the newest backups of the folder to the Trash.
- The backup leaves out the secrets, the clipboard history and the logs.
- Only you, in Terminal, and Openspot's own spots can run it.

</details>

<details>
<summary><code>state backups</code> — Lists the backups in a folder.</summary>

### state backups

`openspot state backups <folder> [--json]`

Needs no use. Works in a read. Any spot can run it.

Prints an item for each backup in the folder, newest first: its `path`, when it was `made`, its `version` and its `mac`.

</details>

<details>
<summary><code>state restore</code> — Replaces Openspot's state with a backup.</summary>

### state restore

`openspot state restore <backup>`

Needs `app`. Fails in a read. Only you can run it.

Replaces the settings, spots and data of Openspot with those of a backup, then starts again.

- What it replaces goes to the Trash.
- It asks for Touch ID or your password first.
- It refuses a backup of a newer Openspot.
- Only you, in Terminal, and Openspot's own spots can run it.

</details>

<details>
<summary><code>update check</code> — Asks for a new version now.</summary>

### update check

`openspot update check`

Needs `app`. Fails in a read. Any spot can run it.

Asks for a new version of the app now.

</details>

<details>
<summary><code>update install</code> — Restarts the app into its update.</summary>

### update install

`openspot update install`

Needs `app`. Fails in a read. Any spot can run it.

Restarts the app into its update, and downloads the update first when Update automatically is off.

</details>

<details>
<summary><code>theme list</code> — Lists each theme with its colours.</summary>

### theme list

`openspot theme list [--json]`

Needs no use. Works in a read. Any spot can run it.

Prints an `item=<name>` record for each theme, with its colours.

- `builtin=true` and `used=true` mark the built-in theme and the one in use.
- The colours are `dark.background=`, `dark.ink=`, `dark.accent=`, and the same of `light`.

</details>

<details>
<summary><code>theme use</code> — Draws Openspot with a theme.</summary>

### theme use

`openspot theme use <name>`

Needs `app`. Fails in a read. Any spot can run it.

Draws Openspot with a theme.

</details>

<details>
<summary><code>theme new</code> — Makes a theme from the built-in one.</summary>

### theme new

`openspot theme new`

Needs `app`. Fails in a read. Any spot can run it.

Makes a theme with the values of the built-in one, and uses it.

</details>

<details>
<summary><code>theme duplicate</code> — Copies a theme and uses the copy.</summary>

### theme duplicate

`openspot theme duplicate [name]`

Needs `app`. Fails in a read. Any spot can run it.

Copies the theme in use, or the named one, and uses the copy.

</details>

<details>
<summary><code>theme rename</code> — Renames a theme.</summary>

### theme rename

`openspot theme rename <name> <new name>`

Needs `app`. Fails in a read. Any spot can run it.

Renames a theme.

</details>

<details>
<summary><code>theme delete</code> — Moves a theme to the Trash.</summary>

### theme delete

`openspot theme delete <name>`

Needs `app`. Fails in a read. Any spot can run it.

Moves a theme to the Trash. Deleting the one in use switches to the built-in one.

</details>

<details>
<summary><code>theme open</code> — Opens a theme's file in the editor.</summary>

### theme open

`openspot theme open [name]`

Needs `app`. Fails in a read. Any spot can run it.

Opens the file of the theme in use, or the named one, in the text editor.

- A built-in theme can't change, so it opens a copy, which it uses.

</details>

<details>
<summary><code>theme reload</code> — Reads the theme in use again.</summary>

### theme reload

`openspot theme reload`

Needs `app`. Fails in a read. Any spot can run it.

Reads the theme in use again from its file, and draws with it.

</details>

<details>
<summary><code>theme set</code> — Sets keys of the theme in use.</summary>

### theme set

`openspot theme set <key> <value> [<key> <value>]...`

Needs `app`. Fails in a read. Any spot can run it.

Sets keys of the theme in use, such as `dark.ink "#FFFFFF"` or `look.corner 20`, and draws with them.

- A built-in theme can't change, so it sets a copy, which it uses.

</details>

<details>
<summary><code>skin use</code> — Draws Openspot with a skin.</summary>

### skin use

`openspot skin use <folder> [--spot <id>]`

Needs `app`. Fails in a read. Any spot can run it.

Draws Openspot with the [skin](../use/skins.md) of a folder, which holds a `skin.toml` and its picture. With `--spot` and a look of the looks folder, only the card of that spot wears the look.

</details>

<details>
<summary><code>skin off</code> — Takes the skin off.</summary>

### skin off

`openspot skin off [--spot <id>]`

Needs `app`. Fails in a read. Any spot can run it.

Takes the skin off, so Openspot draws its glass. With `--spot`, the card of that spot wears no look, only the skin.

</details>

<details>
<summary><code>skin follow</code> — Gives a spot the look of all spots again.</summary>

### skin follow

`openspot skin follow <id>`

Needs `app`. Fails in a read. Any spot can run it.

Gives a spot the look of all spots again, after `use` or `off` with `--spot`.

</details>

<details>
<summary><code>skin edit</code> — Opens the look of a spot.</summary>

### skin edit

`openspot skin edit <id>`

Needs `app`. Fails in a read. Any spot can run it.

Opens Settings › Appearance at the look of that spot.

</details>

<details>
<summary><code>skin show</code> — Prints the folder of the skin in use.</summary>

### skin show

`openspot skin show`

Needs no use. Works in a read. Any spot can run it.

Prints the folder of the skin in use, or nothing.

</details>

<details>
<summary><code>skin open</code> — Opens Appearance.</summary>

### skin open

`openspot skin open [<picture>]`

Needs `app`. Fails in a read. Any spot can run it.

Opens Settings › Appearance, and makes a look of a picture.

</details>

<details>
<summary><code>account show</code> — Prints the public facts of the account.</summary>

### account show

`openspot account show [--json]`

Needs no use. Works in a read. Any spot can run it.

Prints the public facts of the account that signs what you share: `signedIn`, `npub`, `handle`, `since`, `claimed`,
`backedUp` and `sync`.

</details>

<details>
<summary><code>account new</code> — Makes the account key with a handle.</summary>

### account new

`openspot account new [<handle>]`

Needs `account`. Fails in a read. Any spot can run it.

Makes the account key, with the handle, such as `tony` or `tony@openspot.sh`, and prints the account's record. Only
Openspot's own spots can run it.

- It claims the handle on the first registry. A handle that the registry can't claim now stays unclaimed, and Openspot
  claims it at its next launch.

</details>

<details>
<summary><code>account sign-out</code> — Removes the account key from this Mac.</summary>

### account sign-out

`openspot account sign-out`

Needs `account`. Fails in a read. Any spot can run it.

Removes the account key from this Mac, and from iCloud Keychain when it is kept there. Only Openspot's own spots can
run it.

</details>

<details>
<summary><code>account sync</code> — Keeps the account key in iCloud, or not.</summary>

### account sync

`openspot account sync on`

Needs `account`. Fails in a read. Any spot can run it.

Keeps the account key in iCloud Keychain; `off` keeps it only on this Mac. Only Openspot's own spots can run it.

</details>

<details>
<summary><code>account authorize</code> — Prints the header that signs one request as your account.</summary>

### account authorize

`openspot account authorize [--method method] [--body file] <url>`

Needs `network`. Works in a read. Any spot can run it.

Prints the `Authorization` header that signs one request to an `https` link as your account, a
[NIP-98](https://github.com/nostr-protocol/nips/blob/master/98.md) event. Give it the method and the body that you send. `--body -` reads the body from stdin.

- A spot gets it only for a host of its [`[authorize]`](spot-toml.md#authorize), with no prompt.
- Outside a spot, such as in Terminal, it signs with no prompt to a host that an installed spot names in `[authorize]`, since you agreed to it at the install. For any other host it asks for Touch ID or your password first.

```sh norun
curl -H "Authorization: $(openspot account authorize --method POST --body q.sql https://usage.example.com/sql)" \
  --data-binary @q.sql https://usage.example.com/sql
```

</details>
