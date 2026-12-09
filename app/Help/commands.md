# The openspot commands

`draft` · `openspot guide commands` prints this page. It lists the commands of the `openspot` command that a spot or a
terminal can run, and how each one ends. `openspot help` lists every verb, grouped by what it's for.

```sh
openspot help clipboard
openspot emoji list
```

The first call prints the verbs of one noun, then its guide when it has one, such as `screen` or `calendar`. The second
prints each emoji as an item.

## How a call ends

- A call exits with code 0 when it's done, 1 when it failed, 2 when `openspot` doesn't take its words, 3 when it
  needs the app and no app answered, and 4 when the person closed what it showed, as `run` does. Words that `openspot` doesn't take print the verbs of the noun they name, or the
  command they're closest to.
- `openspot help <noun>`, or `--help` after a noun or a verb, prints only its verbs. `openspot help --json` prints each
  verb with its form, its effect and whether it needs the app.
- A call that reads files or asks the Mac gives the same answer whether Openspot is running or not. A call that needs
  the running app starts it, and waits up to 10 seconds. Ctrl-C stops a call, and the stopped work changes nothing.
- `openspot --config <folder> <call>` reaches the Openspot that runs on that config folder. Within a spot, `openspot`
  reaches the app that ran the spot.
- A capability that can't answer prints `status=<word>`. `openspot translate text` prints `status=unknown` when it
  cannot tell the language of the text, `status=missing` when macOS has not downloaded a language,
  `status=unsupported` when it knows no way between the two, and `status=failed` for any other fault.
- Each call that lists or reports, such as `app status`, `power readings`, `account show`, `spot list`, `spot stats`,
  `store list`, `setting list` and `theme list`, prints blocks, the format of a frame. `--json` prints JSON.
- `openspot batch` runs one call for each line of stdin, and prints `---` after each. It stops at the first failure.

## The commands that fail in a read

A read, such as `show`, `search`, `every` or an event's handler, changes nothing and opens nothing, so these commands
fail in it:

- calls that wait for the person: `color pick`, `folder pick` and `access ask`;
- calls that capture the screen: `screen shot`, `screen record start` and `screen record stop`;
- calls that change the Mac or the person's data: `window move`, `clipboard copy`, `clipboard paste`,
  `power lid-closed`, `calendar add`, `reminders add`, `reminders done`, `spot add`, `spot remove` and `spot delete`;
- calls that change Openspot or its places: `app quit`, `app restart`, `app forget`, each call of `theme` but `theme list` and
  `theme open`, `update install`, `spot allow`, and `setting set` of a key that Openspot keeps for the person;
- calls that move the flow of sheets: `route push`, `route back` and `route close`;
- calls that open a window or the panel: `app settings`, `spot open`, `spot choose`, `spot edit`, `spot prompt`,
  `spot share`, `spot review`, `panel edit`, `setting change`, `theme open`, `update check`, `calendar show` and
  `reminders show`.

`calendar add --dry-run` and `reminders add --dry-run` change nothing, so they work in a read. `notify` and `select`
work in a read too. `run` works in a read, but the action it runs can't show a view there.

## Commands

[Build and check a spot](../../docs/build-and-check-a-spot.md) shows how the commands that try a spot work together. In each command, an app is its bundle ID, such as `com.apple.Safari`.

| Command                                            | Does                                                                                            |
| -------------------------------------------------- | ----------------------------------------------------------------------------------------------- |
| `openspot guide [address \| --all \| --find <words>...]` | Prints the map of the docs, with the address and the size of each part. An address prints one part, such as this page; `--find` lists each part that holds the words, and `--all` prints the whole guide. |
| `openspot version`                                 | Prints the version of Openspot, as `openspot --version` does.                                   |
| `openspot notify [--id <id>] [--work] [--action <name>] [--detail <words>] [--icon <icon>] <title>...` | Shows a notification, even when the panel is closed. With no words, it draws the frame on stdin. [A notification](../../docs/reference/commands.md#a-notification) has the options. |
| `openspot notify --remove <id>`                     | Takes the spot's notification with the id away.                                                 |
| `openspot select <item>`                           | Selects an item of the spot's sheet once the spot's next frame shows.                           |
| `openspot attachment add [--id <id>] [--for <time>] <kind>=<value>... [title=<words>] [app=<app>] [icon=<icon>]` | Puts a value in the panel's field as an attachment of its own: `file=` once for each file, `url=` or `text=`. A later add with the same `--id` replaces the attachment. `--for` keeps the attachment that long, also across opens of the panel; with none, it lasts until the panel closes. `icon=` takes what `icon` in spot.toml takes. |
| `openspot attachment add clipboard [--within <age>]` | Puts what the clipboard holds in the panel's field: its files, a link, a text or an image, and nothing for a password. The attachment keeps the first million characters of a longer text, and the spot that takes it gets the whole text, read when people hand it on. An image is saved to a file only then. With `--within`, it adds only a copy that Openspot first saw within the age, as `clipboard read` takes it. It needs `attachment` and `clipboard` in `uses`. |
| `openspot route push <route> [--title <words>] [--replace] [--query <text>]` | Shows a route of the spot over the sheet that shows. `--query` types the text in the field of the new sheet. |
| `openspot route back [--root]`                     | Goes back one sheet of the spot, or to its first sheet.                                         |
| `openspot route close`                             | Takes each sheet of the spot off.                                                               |
| `openspot spot open <id> [--select] [--query <text>]` | Opens the panel on a spot, as a new flow. `--select` only selects its card. `--query` types the text in the field of its sheet, and `show` gets it as `input.openspot.query`. A `openspot.spot.install` handler opens nothing while a sheet or a form shows. |
| `openspot spot push <id> [page]`                   | Pushes a spot, or a sheet of it, over the flow that shows, or opens the panel on it when no sheet shows. |
| `openspot spot pop <id> [--all]`                   | Goes back one sheet of a spot that shows, or to its first sheet.                                |
| `openspot session open <id>`                       | Opens again a session of the timeline as it was: its sheets, its sheet and its text. It runs no action. |
| `openspot session back [<steps>]`                  | Goes to the session before, as `⇧⌘[` does.                                                      |
| `openspot session forward [<steps>]`               | Goes to the session after, as `⇧⌘]` does.                                                        |
| `openspot panel open`                              | Opens the panel, as its key does.                                                                |
| `openspot panel close`                             | Closes the panel.                                                                                |
| `openspot panel reset`                             | Puts the panel back in the middle of the screen, where it opens until you drag it again.        |
| `openspot panel type <text> [--pace <ms>] [--clear]` | Types the text into the field one character at a time, `--pace` milliseconds apart (80 by default), after the text the field holds, or in place of it with `--clear`. |
| `openspot panel key <key>...`                      | Presses each key as the keyboard does, such as `return`, `escape`, `tab`, `up`, `down`, `cmd+k` or `shift+cmd+[`. |
| `openspot panel press <part>`                      | Presses a part of the open sheet by its id, such as a button.                                    |
| `openspot panel state [--json]`                    | Prints what the panel shows: `open=`, `text=`, `sheet=`, `route=`, `selected=`, `menu=`, `chips=` and `moving=`. |
| `openspot panel wait <key>=<value>... [--within <age>]` | Waits until `panel state` shows each fact, for 10 s or the age of `--within`, and fails with the first fact it missed. Each other `panel` call returns once its change is applied, so a script needs no pause between them. |
| `openspot spot choose <id>`                        | Asks for files, and drops the chosen ones on a spot that takes them, as a press of its card does. |
| `openspot spot edit <id>`                          | Opens the Edit sheet of a spot, as Edit in its ⌘K menu does, or a file that doesn't load in the text editor. |
| `openspot spot prompt <id>`                        | Copies a prompt that asks a coding agent to change a spot. A spot that comes with Openspot refuses it, and `spot edit`, `spot delete`, `spot remove` and `prompt change` too. |
| `openspot spot share <id>`                         | Shares a spot, as Share in its ⌘K menu does.                                                    |
| `openspot spot delete <id>`                        | Moves a spot's folder to the Trash, as Remove in its ⌘K menu does. Its data stays.              |
| `openspot spot add <git url, folder, .spot or link to one spot>` | Adds a spot and records it in `spots.lock`, and an update that needs a new use also needs `--yes`. A link to one spot is an https address of a `.spot` file, or a GitHub link to a `.spot` folder, such as `https://github.com/owner/spots/tree/main/clock.spot`, which `store update` keeps up to date. Openspot adds it only when someone signed it, and leaves it off the panel; when your spots have its id, `--replace` moves yours to the Trash first, and `--keep-both` adds it under a new id. |
| `openspot spot remove <id>`                        | Moves a spot that `spot add` or `store get` added to the Trash. Its data stays.                 |
| `openspot spot allow <id> <use>` | Lets a spot that `spot add` added make the calls of a use that its `spot.toml` doesn't name, and records the use in `spots.lock`, as an update with `--yes` does. Only the person can run it. |
| `openspot spot list [--core] [--json]` | Prints an `item=<id>` record for each spot: its `state=` (`ready`, `access` or `review`), its `uses=`, the macOS permissions it `needs=` that are denied or not asked yet, the uses it was `refused=`, the time of its last call of each use as `last.<use>=`, and the permissions that the calls of each use need as `access.<use>=`, or may need as `maybe.<use>=`. `--core` prints each spot that comes with Openspot, with `own=` when a spot of your spots folder takes its place. |
| `openspot setting list [--spot <id>] [--json]` | Prints a record for each row of Settings, of the app and of each spot, or of one spot, `openspot` for the app: `item=`, `spot=`, `name=` (the spot's name), `key=` (what `setting set` takes), `title=`, `value=` (`set` for a secret), `kind=`, `section=`, `icon=` and `detail=`, and for a choice its `options=` and `default=`. |
| `openspot setting remove [--spot <id>] <key>` | Removes a value, a secret too. Only you can, in Settings or in Terminal; a spot cannot. |
| `openspot spot stats`                              | Prints what each spot cost and used. `openspot guide stats` explains it.                        |
| `openspot spot actions [id]`                       | Prints each action of a spot and each command of its uses, with their inputs and outputs as JSON Schema. |
| `openspot schema`                                  | Prints the JSON Schema of `spot.toml`, which an editor checks the file with.                    |
| `openspot timer add <time> <action> [<name>=<value>...]` | Calls an action of the spot at the time; see [Run once, at a time](../../docs/react/on-a-schedule.md#run-once-at-a-time). |
| `openspot spot run <spot> <handler> [--dry-run] [<name>=<value>...]` | Calls one handler of a spot as a call would, with its inputs checked and its bindings live, and prints its frame and values. `--dry-run` runs an action with `dry-run = true` as a read, which prints what it would do and changes nothing. |
| `openspot run <binding>.<action> [<name>=<value>...] [--out <name>] [--stdin <name>]` | Runs an action of a spot that your spot binds, and waits for its values; see [Use another spot](../../docs/connect/other-spots.md). |
| `openspot emit <event> [<name>=<value>...]` | Sends one of your spot's `[events]` to each spot that binds it; see [Tell other spots what happened](../../docs/connect/other-spots.md#tell-other-spots-what-happened). |
| `openspot types [id]` | Writes the types of a `.js` spot to `openspot.d.ts` beside it, and the types of a view to `Openspot.swift` beside the views of a spot, for the spot of the current folder when there is no id, and prints each file. |
| `openspot panel edit`                               | Opens the Library, where you pin your spots to the panel and take them off.                      |
| `openspot panel list [--json]`                      | Prints each of your spots, the ones off the panel first, with panel=true or panel=false.           |
| `openspot panel top <id> [--select]`              | Puts a spot of yours at the top of the panel, and the other spots move along after it. The ones that no longer fit go off the panel. `--select` also clears the search and selects its card. |
| `openspot panel off <id>`                         | Takes a spot of yours off the panel. It stays in the Library and in search.                     |
| `openspot search list [--json]`                    | Prints each spot whose items join the panel's search, in the search's order, with search=true or search=false. |
| `openspot search order <id>...`                    | Puts the items of these spots first in the panel's search, in this order.                        |
| `openspot search on <id>`                          | Puts a spot and its items back in the panel's search.                                            |
| `openspot search off <id>`                         | Keeps a spot and its items out of the panel's search.                                            |
| `openspot search hide <id> <run>`                  | Keeps one item of a spot out of the panel's search. The item stays in the spot's own list.        |
| `openspot search unhide <id> <run>`                | Puts an item hidden from the panel's search back in it.                                           |
| `openspot search hidden [--json]`                  | Prints each item hidden from the panel's search, with its spot and title.                        |
| `openspot store list [--json]`                     | Prints each spot of the store and its step: `get`, or `added` once you have it. First it updates each spot that `store get` installed and you didn't edit, when its store has a newer version that asks for nothing new. `copy` marks a spot whose update waits for `--yes` (`update`) and one you edited (`edited`). |
| `openspot store get <id> [--yes] [--replace] [--keep-both]` | Installs a spot of a store: copies its folder into your spots folder, where search finds it, and leaves it off the panel. A spot that the review would warn of prints the review and installs only with `--yes`. When your spots have its id, `--replace` moves yours to the Trash first, and `--keep-both` installs it under a new id, such as `ports-2`, and its own `openspot spot run ports` runs the copy. |
| `openspot store update [<id>] [--yes]` | Updates a spot that `store get` installed to the newest version of its store, or each such spot with no id. An update that asks for a new use, binding or power prints only what it adds and needs `--yes`. A spot you edited takes no update. |
| `openspot store revert <id> [--yes]` | Moves a spot you edited to the Trash and installs the version of its store in its place. Its data stays. |
| `openspot store add <folder or link>` | Adds a folder that holds spot folders, at any depth, as a source of spots, as the Import spot does, so that `store get` installs them and `store update` keeps them up to date. A link to a public GitHub repository, such as `celishq/openspot/tree/main/examples`, adds each spot folder of the repository at any depth, or only those under the folder that the link names. |
| `openspot store remove <folder or link>` | Removes a store that `store add` added, and deletes the copy that Openspot keeps of a GitHub store. The spots you got from it stay. |
| `openspot store open [<id>] [--search <text>] [--file <spot folder or link>]` | Opens the Store tab of the Library when given nothing, at the page of a spot when given its id, with the words of `--search` in its search, or at the review of the spot folder or the link to one spot of `--file`, which it can install. |
| `openspot store folders [--json]`                  | Prints the built-in store Openspot, then each store that `store add` added, with its name and whether its folder is found. |
| `openspot playground open [<page>]`                | Opens the Playground, at a page such as block/text, example/<name> or mine/<name>.              |
| `openspot spot new <name> --from <kind>`           | Writes a spot folder that works, from the kind `button`, `list`, `number` or `form`.             |
| `openspot spot log <id>`                           | Prints the last calls of a spot, with their stdin, stdout, stderr and exit code.                |
| `openspot spot build <id>`                         | Runs the `build` of a spot's `spot.toml` when a file of its folder is newer than its program.   |
| `openspot check spots [--json] <folder>`           | Runs each `build` that is due, loads and runs each spot of the folder once, and prints a `fault` block for each error. On stderr, it notes each spot that takes a way past a shell script, and each that tells another app to act with `osascript`, which the spot sandbox refuses.         |
| `openspot check sheet`                             | Reports the faults of a sheet on stdin.                                                         |
| `openspot render sheet [--view <file>] <file.png>` | Draws the sheet on stdin to a picture, with its view from a Swift file.                         |
| `openspot render card <size> <file.png>`           | Draws the card of the sheet on stdin at a size, such as `wide`, to a picture.                   |
| `openspot render spot <id> [--sample <name>] <file.png>` | Draws the sheet of an installed spot, or with `--card <size>` its card, in the dark appearance, or the light one with `--light`; with `--sample`, from one of its samples, such as `1-sunny-morning`, and runs none of its code. |
| `openspot render panel [--arrange] [--at <id>] [--view <view>] [--group <grouping>] [--store-tab] [--tab <tab>] [--hide-pane] [--menu-at <x,y>] [--actions-at <x,y>] [--drag <id,x,y>] [--from <x,y>] [--place <place>] [--fold <groups>] [--smallest] [--search <text>] [--hold] [--light] <file.png>` | Draws the panel with each installed spot on it, dark or light; `--search` alone draws what a search finds; `--arrange` draws the Library window, with the words of `--search` in its search, at the item that `--at` names, such as `clock`, in the view that `--view` names, `icon` or `list`, grouped as `--group` names, `none`, `location` or `panel`, with that spot's Information unfolded with `--store-tab`, at the tab of the list that `--tab` names, `library` or `store`, without its panel pane with `--hide-pane`, with the menu that a right click opens at the point of the window that `--menu-at` names, with the ⋯ menu of the details that a click at the point of the window that `--actions-at` names opens, with its first submenu open, with the spot that `--drag` names picked up from the pane or the list, or from a tile at the point of the window that `--from` names, and held at its point of the window, with the sections that `--fold` names folded, such as `Featured,New`, with the preview of the place of Where It Shows that `--place` names, such as `search` or `search-items`, under the pointer, and at its smallest width with `--smallest`; `--hold` draws the panel while `⌘` is held. |
| `openspot render settings [--at <where>] [--light] <file.png>` | Draws a page of Settings as the Library window shows it, opened at a place as `app settings --at` opens it, dark or light. |
| `openspot render playground [--at <page>] [--light] <file.png>` | Draws the Playground window, opened at a page as `playground open` opens it, dark or light. |
| `openspot render store [--place <name>] [--sample <id>] [--sheet] [--light] <id> <file.png>` | Draws the page of a spot of the Store as the Library window shows it, dark or light, at My spots or at the place that `--place` names, such as `Openspot`, at the sample that `--sample` names and as its sheet with `--sheet`. |
| `openspot prompt new <words>...`                   | Prints a prompt that asks a coding agent to build a spot that does what the words say.          |
| `openspot prompt change <id> [words]...` | Prints a prompt that asks a coding agent to change a spot as the words say, with what the stats counted of it over 14 days, or with no words a goal that follows those counts, or else a review of the spot. |
| `openspot prompt theme <name> <words>...`          | Prints a prompt that asks a coding agent to change a theme as the words say.                    |
| `openspot date read [--morning h:mm] [--evening h:mm] [--later hours] [--weekend saturday\|sunday] <words>...` | Prints the date the words name, such as `tomorrow 3pm`, `2h`, `251226`, `next christmas`, `later`, `the weekend`, `3 days ago` or `morgen 15:00` in a language of the Mac, as `item=yyyy-MM-dd HH:mm` in the zone of the Mac, or with no time `item=yyyy-MM-dd`, `time=true` or `false`, and `at=` in ISO 8601, at the morning for a day with no time. Six or eight digits are a date in the order of the region. `--morning` (8:00) and `--evening` (19:00) set those times, `--later` (3) the hours that `later` waits, and `--weekend` (saturday) the day the weekend starts. It prints nothing when the words are more than a date. |
| `openspot browser tab <app>` | Prints the `url=`, `title=` and `app=` of the front tab of the browser `<app>`, or nothing when it is not running. |
| `openspot browser page <url> [--html]` | Prints the `url=`, `title=` and `app=` of the open tab that shows the page, in any browser, or with `--html` the HTML of its page. It prints nothing when no tab shows it. |
| `openspot browser tabs <app>` | Prints a record for each tab of each window of the browser `<app>`: `url=`, `title=`, `window=` (1 is the front window), `index=`, `active=` and `app=`. |
| `openspot browser open <url> [--app <app>]` | Opens the page in the browser `<app>`, or in the default browser. It needs `browser` in `uses`. |
| `openspot browser close <app> [--url <url>]` | Closes the front tab of the front window of the browser `<app>`, with `--url` only while it shows that page, and prints `closed=true` or `false`. It needs `browser` in `uses`. |
| `openspot selection read <app>` | Prints what is selected in the app `<app>`, and its `app=`: a `file=` for each file selected in Finder, or the `text=` selected in another app. It prints nothing when the app is not running or has no selection. |
| `openspot front app` | Prints the `app=` bundle ID, `name=` and `path=` of the app in front of Openspot, or nothing. |
| `openspot clipboard read [--within <age>]` | Prints the text on the clipboard. With `--within`, it prints it only when Openspot first saw that copy within the age: seconds, or a number with `s`, `m`, `h` or `d`, such as `2m`. |
| `openspot access list` | Prints an `item=<id>` record for each macOS permission that a spot can need: `accessibility`, `automation`, `screen`, `calendars`, `reminders`, `camera`, `microphone`, `input` and `helper`. Each has its `title=`, its `access=`, the `spots=` that are on and need it for a call they make, and the spots that may need it for some forms of a call as `maybe=`. Then it prints `app=`, `path=` and `access=` for each app that Openspot reads. A permission is `allowed`, `denied`, `unasked`, or `unknown`, as for an app that is closed. The record of the selected text has `app=accessibility`. |
| `openspot access grant <id>` | Opens the ask in the panel, which walks the person through each macOS permission that a spot lacks, one at a time. With a permission, such as `screen`, it walks them through that one. |
| `openspot access grant --next` | Takes the step the ask waits on: asks macOS, which shows its own question or its switch in System Settings, or restarts Openspot for a step that needs it. |
| `openspot access grant [--end]` | Prints the guided grant that runs: an `item=grant` block with its `spot=`, `title=`, the `ask=` that says what it would like to do, the `step=` it waits on and the `allow=` words of its main button, then an `item=<access>` block for each step with its `title=`, the `icon=` and `color=` it has in Settings, its `state=` (`done`, `now` or `next`), the `place=` of its switch in System Settings, `how=` the line that says where to turn it on when it turns on only there, `why=` the spot needs it. It prints nothing when none runs. `--end` ends it. |
| `openspot access ask <app\|accessibility>` | Asks macOS for Openspot's permission for the app, or to Accessibility, when the person has not chosen yet, and prints its record. |
| `openspot emoji list [--tone name]`                | Prints each emoji as an item, with its name in the language of the Mac. An emoji that takes a skin tone has `tones=`, its forms in each tone from none to dark, split by spaces. |
| `openspot symbols list`                            | Prints each symbol of the Character Viewer as an item.                                          |
| `openspot translate text [--from code] [--to code]` | Translates the text on stdin. `openspot translate languages` prints the languages it knows.     |
| `openspot theme <verb>`                            | Lists the themes, and uses, makes and changes one: `list`, `use`, `new`, `duplicate`, `rename`, `delete`, `open` and `reload`. |
| `openspot theme list [--json]` | Prints an `item=<name>` record for each theme, with `builtin=true` and `used=true` where they hold, and its colours: `dark.background=`, `dark.ink=`, `dark.accent=`, and the same of `light`. |
| `openspot app restart` | Ends the running app and starts it again. A guided grant at a step that needs the start, such as Screen Recording, opens again at that step. |
| `openspot app forget` | Moves the settings, spots, data and caches of Openspot to the Trash, removes its account key and the secrets of its spots from the Keychain, then quits, so its next start is a first start. The app stays. It asks for Touch ID or your password first. Only Openspot's own spots can run it. |
| `openspot app settings [--at <where>]` | Opens the Library at General under Installed, or at a place when one is given: `access`, `access/<id>`, `spot/<id>`, `row/<spot>/<key>`, `attention`, `general`, `keys`, `look`, `account` or `search/<words>`. |
| `openspot account show [--json]`                   | Prints the public facts of the account that signs what you share.                               |
| `openspot account new [<handle>]` | Makes the account key, with the handle, such as `tony` or `tony@openspot.sh`, and prints the account's record. Only Openspot's own spots can run it. |
| `openspot account sign-out` | Removes the account key from this Mac. Only Openspot's own spots can run it. |
| `openspot account sync on` | Keeps the account key in iCloud Keychain; `off` stops it. Only Openspot's own spots can run it. |
