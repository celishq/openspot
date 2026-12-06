# Use Openspot

This page is for the person who uses Openspot: the keys of every spot, its Settings, where a spot shows, and the look
of the app.

## Use the keys of a spot

Every spot answers the same keys, so you learn them once. A key means the same act on a card and on a value, such as a
row, an entry or the card of an attachment: Return does the main act, which copies a value; `⌘` Return pastes a value
into the app you were in; `⌘,` opens the Settings of what is selected; `⇧` widens the act of the same letter, as `⇧⌘Y`
opens the whole Timeline and `⇧⌘C` copies a path or a link. No spot's action takes one of these keys for another act.

| Key        | Does                                                                          |
| ---------- | ----------------------------------------------------------------------------- |
| Return     | Runs the spot's one action that has a title and closes the panel, or opens its sheet. |
| `⌘,`       | Opens Settings at the spot: its uses, its keys, each setting and its places. |
| `⌘Y`       | Opens the Timeline with `spot:<id>` typed: what the spot kept. Delete the word to see every spot. |
| `⇧⌘Y`      | Opens the Timeline, whatever card is selected. It is the Timeline's own key, which its Settings change. |
| `⌘P`       | Peeks at the selected row of a sheet: its whole text, picture, file or link. Page Up and Page Down (`fn` ↑ and `fn` ↓), or the trackpad, scroll a long text. |
| `⌘N`       | Makes a new item in a spot that keeps them, such as a link. It is also the first row of the sheet. |
| `⌘K`       | Opens the menu of all actions.                                                |

- A press of a card, its key, a click in the menu bar and its slash command do what Return does.
- A right click or a force click on a card, or on a row of a sheet, does what `⌘K` does.
- The ⌘K menu of a card starts with what you do with the spot, then Settings, Edit and Change Icon, then Move to Trash.
- A spot whose Return runs its action, such as Dictate, shows its sheet from Open in its ⌘K menu.
- Move to Trash, or `⌘⌫`, takes the spot off at once and moves its folder to the Trash when its toast ends. A click on
  the toast or `⌥⌘O` puts it back. Its data and its settings stay, so the spot has them again when you install it again.
- An action that deletes, such as Delete in Links, waits behind a toast for 10 seconds, and a click on it or `⌥⌘O`
  undoes it. Time to undo, in the General section of Settings, sets that time: 5, 10, 20 or 30 seconds.
- An install of a spot whose id your spots have already asks, as Finder does: Replace moves yours to the Trash, Keep
  Both installs the new one under a new id, such as `ports-2`, and Stop leaves both as they are.
- A spot you installed updates from its store while you leave its files as they came. The Store shows the day of its
  version, such as "Updated 3 Nov". An update that asks for a new use waits for your yes, and names only what it adds.
  Once you edit the spot, it takes no update: the Store says "Edited, updates paused", and `openspot store revert`
  moves your copy to the Trash and puts the store's version back. Its data stays.
- Edit copies a prompt that sends an agent to the spot's file. You change a spot there, not in its Settings.
- A spot that comes with Openspot is always on, and has no Edit and no Move to Trash. Its − in Arrange takes it off the panel.
- A card with a lock can't run yet. A press of it asks you for what it needs, in the panel; see
  [Let a spot use what it needs](#let-a-spot-use-what-it-needs).

## Come back to where you were

The panel keeps your place when you click outside it. Open it again within 90 seconds, and you're back on the same
page of the same spot, with your text selected so you can type over it. After 90 seconds it opens on an empty search.
Keep your place, in the General section of Settings, sets that time: 30 seconds, 90 seconds, 5 minutes or 1 hour.

| Key        | Does                                                                          |
| ---------- | ----------------------------------------------------------------------------- |
| Esc        | Goes back one level: clears the text, then the page before, then the panel. On an empty panel it closes it. |
| `⌘W`       | Closes the panel from anywhere. The next open starts on an empty search.      |
| `⌘[`, `⌘]` | Goes back or forward a page within what you're doing.                         |
| `⇧⌘[`      | Brings back what you did before, one session at a time, from a page or the panel. |
| `⇧⌘]`      | Goes to the session after, and past the newest one back to the panel.          |

- An Esc that closes the panel, or `⌘W`, ends what you were doing, so the next open is clean.
- A click outside, the panel's key, and an action that closes the panel, such as a paste, keep your place.
- Opening a spot by its own key starts on that spot, not on the place you left.
- A session counts when you ran something in it or stayed on its page for 2 seconds, and two sessions of the same
  page in a row count once. The Timeline keeps them, so `⇧⌘[` reaches them after Openspot restarts too.

## Get spots in the Store

The Store is the window that shows which spots you have and where they come from. Open it with the Store card,
with "Look in the Store" at the end of a search, or with `openspot store open`.

1. Look at the sidebar. My spots holds each spot you have, under Updates, Yours and Comes with Openspot. Under
   Stores come Openspot, the spots that ship with the app, then each folder or GitHub link you added with Add Store….
   A store shows each spot as the card of its first sample, or as its icon when it draws no card. Its search takes
   the name of a spot or what you want to do, such as "keep my Mac awake", and when nothing in it matches, it names
   each other store that has a match.
2. Click a spot. Its page shows its card, drawn from its first sample, its readme, and what it uses, runs by itself and
   can also do, before you install it. Above the card, the size switch shows it at each size it draws, from 1×1 to 4×2,
   and as its open sheet, which a click on the card also opens. The sample menu, or ‹ and ›, shows its other samples.
   Samples hold made-up data, and showing them runs none of the spot's code. Show Files lists its files, and a click
   on one shows it in Finder.
3. Press Install on its page, and it is copied at once, since the page is its review. Install on its card, or a drag
   onto My spots, opens its page over the list, and nothing is copied until you press Install there. While you drag, My spots says
   Drop to install.

- Once the spot is yours, its page says Installed, or Comes with Openspot, and offers Open, which opens its sheet, and
  a ⋯ menu with Settings, Show in Finder and Remove. A row of My spots has the same menu. Update shows when a newer
  version waits for your yes, and the menu offers Revert… when you edited it. On the page of a spot of the Openspot store,
  or of a spot from a GitHub link to one `.spot` folder, the ⋯ menu offers Copy Link: an `openspot.sh` page that opens
  the spot in Openspot, or offers the download to a Mac without it. Update names only what the new version
  adds. Revert asks before it moves your copy to the Trash.
- The search at the top of the sidebar keeps only the spots of the chosen place that match. Back and forward step
  through the places and pages you opened, as in Settings.
- Add Store… takes a link to a public GitHub repository, such as `github.com/celishq/openspot/tree/main/examples`.
  The store holds each `.spot` folder of the repository at any depth, or only those under the folder that the link
  names. Openspot checks it for a new commit at most once an hour, when the Store opens, and keeps its last copy, so it
  works offline. A spot with a view that its store didn't build needs the Command Line Tools, and its page says so on a Mac without them.
- A link opens the Store from any page: `openspot://store/<id>` opens the page of a spot, and
  `openspot://store?search=<words>` the Store with the words in its search. `openspot://spot/<id>` opens the panel on a
  spot of yours. `openspot://install?from=<link>` fetches one spot, from an https address of a `.spot` file or a GitHub
  link to a `.spot` folder, and opens its page as its review; nothing is copied until you press Install. The Nightly
  build takes the same links as `openspot-nightly://`.
- Each act of the Store is also a command, so an agent can do it: `openspot store list`, `store get`, `store update`,
  `store revert`, `store add`, `store remove` and `store open`.

## Change Settings

Settings is one window with every setting of Openspot and of its spots. Search for Settings in the panel and press
Return to open it, or press `⌘`, in the panel. `⌘,` on a card opens it at that spot.

Its sidebar holds your account, then the pages of Openspot, then a page for each spot:

| Page            | Holds                                                                                          |
| --------------- | ---------------------------------------------------------------------------------------------- |
| Account         | The account that signs what you share; see [The account](TRUST.md#the-account).               |
| Needs Attention | Each spot that can't run yet, with Allow…. It shows only when something waits.                 |
| General         | Open at login, Use openspot in Terminal, and Developer, folded: slow motion and handle registries. |
| Keyboard        | Every shortcut of Openspot and of its spots, on a map. A key that two of them use shows in red. |
| Appearance      | The themes, on your wallpaper. A click on a theme uses it.                                     |
| Privacy         | What macOS gives Openspot, and the spots that use each access.                                 |
| Context Menu    | The order of the actions that ⌘K shows on a link, a text or a file.                            |
| A spot          | Its live card, its settings, Where It Shows, its shortcuts and the access it uses.             |

- A click on a key waits for the new key. Type it, press Esc to keep the old one, or press `⌫` to remove it. A key is
  a shortcut such as `ctrl+option+k`, a shake, or a tap of one modifier, such as `option`.
- A switch changes at once. A field keeps its value when you press Return, and an empty field removes it.
- The search field at the top of the sidebar finds a row in every section. A click on a result opens its page.
- The panel's search finds each row too. Return on one opens Settings at the row.
- `openspot app settings --at <where>` opens Settings at a place, such as `access/screen`, `spot/notes` or `keys`.
- `openspot setting list` prints each row, and `openspot setting set` changes the same values: `menubar`, `window`,
  `open`, `float` and `key.<action>` of a spot, and `attachment`, which [Show beside the search field](#hand-what-you-work-on-to-a-spot) sets.

## Start over

Search Forget everything and press Return. The page lists what goes, and Forget everything waits behind a toast you can
undo, then asks for Touch ID or your password. Openspot then moves your spots, your settings, your history and its caches to the Trash, removes your account key and the
secrets of your spots from the Keychain, and quits. The app stays, and its next start is a first start. The key also
leaves your other Macs, since it syncs through iCloud Keychain. While your account's words are not backed up, the page
says so, and Back up my words opens your account in Settings. Esc keeps everything.

## Let a spot use what it needs

A spot runs with each use it declares, or not at all. Settings › Access shows each spot that can't run under Needs
you, with one line of what it lacks.

- Allow… gives a spot the macOS access it lacks, as a press of its card does. An alert on Settings shows what the spot needs and why, with Allow and Not Now.
  Allow shows macOS's question or its switch. Once you turn it on, the panel comes back at the next access, which waits for
  your press. When the last one is on, the spot opens.
- Allow… also allows the use that a spot tried and its `spot.toml` doesn't name, such as `network`.
  `openspot spot allow <id> <use>` does the same in Terminal.

[Trust in Openspot](TRUST.md#settings--access) says what each state means and what Openspot passes to a spot.

## Choose where a spot shows

Put a spot in the menu bar, in a window or in a float from its page in Settings, when the spot offers that place.
A spot that adds actions to the menu of a link, a text or a file, as RSS adds Add RSS feed, has a Context Menu switch
on that page too. Turn it off, and those actions leave every such menu while the spot stays on.

Drag the empty space between the cards, the search field while it is empty, or the dots above the field, which show while the pointer is over a part of the field that moves the panel, to move the panel. While you drag, two dashed lines mark the sides of the panel at the middle of the screen: near the middle the panel snaps between them and stays there until the pointer moves well away, and the lines light up. It opens at that same place from then on. Search Reset Panel Position and press Return to put it back in the middle.

Arrange the panel in Arrange: press `⌘K` on a card and choose Arrange, press the Spots card, or run `openspot panel edit`.
The panel moves to the middle of the screen, and goes back to your place when Arrange ends. The screen dims, and your spots that are not on the panel sit in even columns on both sides of the panel, sorted by
name. Type in the field at the top to keep only the matches. Drag a spot onto a free slot to pin it there, drag a card
off the panel to take it off, or drop a spot on a card to swap the two. A lifted spot takes the size of the slot it
lands in. The 4 / 6 / 8 switch sets the columns, and ✓ or Esc ends Arrange. Open the Store, at the bottom, opens the
Store.

For a quick change, hold `⌘` and move the pointer over the panel: drag a card to move it, and its − takes it off. Each
free slot shows a +, and the hint counts your spots that are off the panel. Click a + to pick one of them from a short
list: type to narrow it, and Return pins the chosen spot there. A release of `⌘` ends it. The panel has 7 rows and 4, 6
or 8 columns. Each spot stays at the cell you drop it in. A drop on a smaller hole shrinks the card to fit, and a bigger
card pushes the others on. A spot with no room is found by search, and counts as off the panel.
`⌘K` Add to panel on a spot that search finds puts it at the top of the panel, clears the search and selects its card, as `openspot panel top <id> --select` does.

Type `/spots` to list all your spots, the ones off the panel first. `⌘K` Add to panel on a row puts that spot at the top of the panel.

- A float shows the spot in a small window at the pointer, which a key or a shake opens, and which stays while you work
  in other apps.
- A window opens the sheet in a normal window, which you move, resize and close.
- A spot of yours starts off the panel, so a new spot doesn't fill the panel. New spot puts the spot it makes at the top of the panel, and so does an install from the Store, at the spot's own size.
- The card of a spot you add marks New at its top-right corner until you use it or next close the panel with its cards in sight.
- Each spot that comes with Openspot is on, and search finds it. Only the ones Openspot starts with sit on the panel.

## Order the search

A match in a row's title shows above a match in its subtitle or keywords. Among matches of the same kind, the rows of a
spot higher in the search order show first. Links, Snippets and Shortcuts start at the top, Spots, which finds your
spots by their names, among the rest, and Openspot's own Settings at the bottom. A spot that shows only in the search,
such as System Settings, shows its rows and not itself. `openspot search order <id>...` sets the order. The Spot in Search
switch under Where It Shows, in the spot's own Settings, keeps a spot and its rows out of the search, as
`openspot search off <id>` does. Items in Search keeps only its rows out, and search still finds the spot by its name,
as Emojis & Symbols starts.

To keep one row out of the search, select it and choose Hide from Search in its `⌘K` menu. The row stays in its own
spot, and the notification undoes the hide with a click or `⌥⌘O`. The spot's own Settings list each hidden row under Hidden
from Search, where Show in Search puts it back. `openspot search hide <id> <run>` and `openspot search unhide <id> <run>` do the same.

While you type more letters, the rows already shown keep their places, and only the ones that no longer match go.

## Hand what you work on to a spot

When you open the panel, what Selection, Browser Tab and Clipboard read, such as the files you selected in Finder, shows
as a small stack of cards on the right of the field. On the Settings page of each, the Search Field switch in Where It
Shows hides or shows its card, and Access shows whether macOS lets Openspot read what it needs. `⌘,` on a card
opens that page, and so does Return on a card that Openspot may not read yet. Nothing else
changes until you press Tab.

| Key        | Does                                                                                  |
| ---------- | ------------------------------------------------------------------------------------- |
| Tab        | Opens the card's menu under it: its preview, then each action that takes it. Tab again turns to the next card. |
| `⇧` Tab    | Turns to the card before.                                                             |
| Return     | Runs the selected action with the card. It copies the card until you move another action first. |
| `⌘` Return | Pastes the card into the app you were in.                                             |
| `⌘,`       | Opens the Settings of the spot that gave the card.                                    |
| Esc        | Closes the menu and brings back the panel. A second Esc closes the panel.              |

- A right click or a force click on the cards opens the same menu.
- Typing filters the actions of the menu.
- When the text starts with `/`, Tab completes the slash command instead.
- A card shows only when a spot takes it. Clipboard shows what you copied in the last 2 minutes, and the copy before it as a second card.
- A file comes with Copy, Show in Finder (`⌘R`), Copy Path (`⇧⌘C`), Open (`⌘O`) and Paste (`⌘` Return) first, a link with Copy URL
  and Open, and a text or a colour with Copy. Each chip's menu ends with Settings (`⌘,`), which opens the Settings of the spot that gave it. A copied picture has no Show in Finder, since its file is Openspot's own
  copy. A file in Files, in the Timeline or in the search gets the same actions in its `⌘K` menu, after its own.
- Hold `⌥` in the menu, and the selected action reads Always first. `⌥` Return runs it and puts it first for every thing
  of that type, such as every image, so Return runs it next time.
- Drag an action up or down in the menu to move it for that type. Settings › Context Menu lists the order of each type
  on a tab of its own: drag a row, or use Move Up and Move Down, and Reset Order gives a type back the order it had. A
  type with no order of its own, such as Images, shows the order of Files until you move one of its actions.
- The order of the actions of each type sits in `~/.config/openspot/config.toml`. A type with no line of its own, such as
  `image`, takes the line of `file`, and `*` holds every other action:

  ```toml
  [action-order]
  file = ["openspot/things.file", "openspot/things.reveal", "openspot/things.path", "openspot/things.open", "openspot/things.paste", "*"]
  link = ["openspot/things.url", "openspot/things.link", "*"]
  ```

Browser Tab reads Safari, Safari Technology Preview, Google Chrome, Google Chrome Canary, Arc, Brave, Microsoft Edge,
Vivaldi and Opera. To read another browser, name its bundle ID and its family, `chromium` or `safari`, in
`~/.config/openspot/config.toml`:

```toml
[browsers]
"company.thebrowser.dia" = "chromium"
"com.kagi.kagimacOS" = "safari"
```

A browser of the Chromium family answers as Chrome does, and one of the Safari family as Safari does. A line for a
browser that Openspot already reads changes its family.

## Find what you copied

Press `⇧⌘Y` in the panel, or type `/timeline`, or search for Timeline, and press Return. It lists what you copied and
what your spots kept, newest first. Clipboard History opens it with `spot:clipboard` typed, for your copies alone. The last six hours show one entry a row. Older entries fold into a row for
each part of today, Night, Morning, Afternoon and Evening, each day of this week, Last week and each week before, with how many copies it holds and the
apps they came from. `⌘P` on such a row lists its newest entries, and Return opens them all. A search lists every entry
that matches, one a row. Delete the word to see every entry, or search for Recent Sessions to see the places you were. It keeps each entry for as long as Keep for in its Settings says, 30 days by default. Type to find an
entry by its words, the best match first inside each day.

| Word                         | Keeps                                                          |
| ---------------------------- | -------------------------------------------------------------- |
| `spot:notes`                 | The entries of one spot.                                       |
| `since:2h`                   | The entries of the age, such as `30m`, `2h` or `7d`, or today.  |
| `sort:oldest`, `sort:newest` | Every entry, listed by time in that order, also as you search. |
| `is:session`                 | Your sessions, which no other words list. It is the same as `tag:session`. |
| `tag:work`, `-tag:work`      | The entries of a tag, or every entry without it.                |
| `on:2026-11-26`              | The entries of a day, a part of it, such as `2026-11-26-morning`, or a week, such as `2026-W48`. |

A word works as you type it. `spot:cli` already keeps Clipboard, and `is:s` your sessions. A word that can't be right
yet, such as `since:2`, keeps everything until you finish it. While you type a word such as `spot:`, the Timeline lists
what it can become under Filters, and Return types the one you pick.

| Key        | Does                                                                  |
| ---------- | --------------------------------------------------------------------- |
| Return     | Copies the entry.                                                     |
| `⌘` Return | Pastes the entry into the app you were in.                            |
| `⌘⌫`       | Forgets the entry. Click the message that shows to put it back.       |
| `⌘K` Pin   | Keeps the entry above the rest, under Pinned, for as long as you like. Unpin lets Keep for take it again. |
| `⌘1`–`⌘9`  | Copies the entry of that number. Hold `⌘` to see the numbers.         |

- macOS tells no app when the clipboard changes, so Openspot looks for a new copy: each half second while the panel
  shows, each second while you use the Mac, and each 10 seconds after half a minute with no key or click. It looks at
  once when another app comes to the front, and not at all while the screen sleeps or is locked.
- The Clipboard spot keeps each copy, also while the panel is closed. It keeps a picture, and a file of up to 25 MB,
  as a copy, so the entry still pastes after you delete the file. It keeps nothing that a password manager copied.
- A copy shows the icon of the app you copied it from. A copied picture shows itself, and a copied colour, such as
  `#ff3b30`, a square of itself.
- Timeline's Settings set Keep for, and Show in search, which adds the three newest entries that hold your words under
  the other results of the panel's search, and the hours at which the morning, the afternoon and the evening start,
  5:00, 12:00 and 17:00 by default. Its `⌘K` menu holds Pause Timeline for an Hour and Resume Timeline.
- Tab on an entry hands it to a spot that takes it, such as Translate for a text. Its `⌘K` menu lists the same spots after
  Copy, Paste and Forget.
- When a spot fails, the Timeline keeps the failure: its stdin, stdout, stderr and exit code. Failures show only under
  `spot:<id>` or `tag:failure`, and Return copies one. A failure that repeats stays one entry. Click the warning sign
  on a card, or its failure message, to see them. `⌘K` on one copies a prompt for AI to fix the spot, or edits it.
- `is:session` lists your sessions, and Recent Sessions opens the Timeline with it typed. Return on one opens it again as it was, with its pages and its text, and
  `⇧⌘[` goes back from there. A session of the same page moves up instead of showing twice.
- Turn off Keep history in the Settings of Clipboard to keep no copy.

## Rename a slash command

Rename or remove a slash command, or keep a spot out of the search, in `~/.config/openspot/config.toml`. Here `/note`
becomes `/n`, Notes leaves the search, and the emoji show in it:

```toml
[[spots]]
id = "notes"
search = false
commands = { note = "n" }

[[spots]]
id = "emoji"
search-items = true
```

`search-items = false` keeps only a spot's rows out of the search.

`""` as the new word removes a command.

## Change the look of Openspot

A theme gives Openspot its colours, glass, sizes, type and motion. Change it to make Openspot look your way.

Open Themes in Openspot, and press Return on a theme to use it, or click one in Settings › Appearance. To change one, run `openspot theme open`, which opens
the file of the theme in use, or a copy of `Openspot` the first time. This file gives Openspot the look of Dracula:

```toml
[dark]
background = "#282A36"
ink = "#F8F8F2"
accent = "#BD93F9"
highlight = "#FF79C6"

[light]
background = "#FFFBEB"
ink = "#1F1F1F"
accent = "#644AC9"
highlight = "#A3144D"

[look]
glass = "regular"
backdrop = "tint"
corner = 20
```

Then draw Openspot with it:

```sh
openspot theme reload
```

`[dark]` and `[light]` each hold the colours of one appearance of the Mac, and `[look]` holds the choices of both:

| Key                   | Section             | `Openspot`               | Is                                                       |
| --------------------- | ------------------- | ------------------------ | -------------------------------------------------------- |
| `background`          | `[dark]`, `[light]` | `#000000`, `#FFFFFF`     | The colour of the panel, which tints the glass and the windows. |
| `ink`                 | `[dark]`, `[light]` | `#FFFFFF`, `#1C1C1C`     | The colour of text and glyphs.                           |
| `accent`              | `[dark]`, `[light]` | `accent`                 | The colour of a selection and each chosen state.         |
| `highlight`           | `[dark]`, `[light]` | the `ink`                | The colour of the search field, the keys and a filled card. |
| `good`, `warn`, `bad` | `[dark]`, `[light]` | `green`, `orange`, `red` | The colours of a value that is fine, needs a look, or failed. |
| `glass`               | `[look]`            | `regular`                | `clear` shows what is behind the panel, and `regular` frosts it. |
| `backdrop`            | `[look]`            | `blur`                   | `blur` blurs what is behind the panel, `tint` lays the `background` over it, and `veil` does both. |
| `reach`               | `[look]`            | `tiles`                  | `tiles` lays the backdrop around the tiles, and `screen` covers the screen. |
| `corner`              | `[look]`            | `26`                     | The corner of a card in points, which every other corner follows. |
| `density`             | `[look]`            | `1`                      | A factor on every gap and padding: `0.5` is tight, `1.5` is roomy. |
| `type`                | `[look]`            | `13`                     | The size of the text in points, which other text follows. |
| `speed`               | `[look]`            | `1`                      | A factor on the speed of every motion: `2` is twice as fast. |

- A key that a theme lacks keeps the value of `Openspot`.
- A colour is `#RRGGBB`, `#RRGGBBAA`, or a colour of the Mac: `accent`, `green`, `orange` or `red`.
- `openspot theme reload` prints a line for each value it can't read, and keeps the look as it was.

## Keep more than one theme

Each theme is a folder, `themes/<name>.theme` in the folder of your config, with its `theme.toml` inside.

```sh
openspot theme list
openspot theme new
openspot theme use "Openspot copy"
```

| Command                                   | Does                                                                   |
| ----------------------------------------- | ---------------------------------------------------------------------- |
| `openspot theme use <name>`               | Draws Openspot with a theme.                                           |
| `openspot theme new`                      | Makes `Theme 2`, then `Theme 3`, and uses it.                          |
| `openspot theme duplicate [name]`         | Copies the theme in use, or the named one, as `<name> copy`.           |
| `openspot theme rename <name> <new name>` | Renames a theme.                                                       |
| `openspot theme delete <name>`            | Moves a theme to the Trash.                                            |
| `openspot theme open [name]`              | Opens the file of the theme in use, or the named one.                  |

Openspot comes with built-in themes, such as `Openspot`, `Openspot Liquid` and `Dracula`, which can't change. Duplicate
one to change it.

## Set a value exactly

Set a value exactly when the value that Openspot works out isn't the one you want, such as square windows. Name a colour
or a strength in `[dark]` or `[light]`, and a size, a time or the backdrop in `[advanced]`:

```toml
[dark]
solid = "#FF79C6"
fill = 0.12

[advanced]
window-corner = 6
column-gap = 6
press-bounce = 0
```

| Key                                                                 | Section             | Sets                                                   |
| ------------------------------------------------------------------- | ------------------- | ------------------------------------------------------ |
| `solid`, `on-solid`, `glyph-on-solid`                               | `[dark]`, `[light]` | A filled card, its text and its glyph.                 |
| `glass-tint`, `corner-fill`, `window`                               | `[dark]`, `[light]` | The tint of the glass, the fill behind a corner button, and a window. |
| `confirm`                                                           | `[dark]`, `[light]` | The words of an action that deletes. |
| `backdrop-tint`, `card-shadow`                                      | `[dark]`, `[light]` | The colour of the backdrop's `tint` and `veil`, and of the shadow under the glass. |
| `fill`, `selected`, `disc`, `chip`, `control`, `track`, `secondary` | `[dark]`, `[light]` | Strengths of the `ink` from 0 to 1, such as the fill of a card. |
| `menu-dim`                                                          | `[dark]`, `[light]` | How much of each other card shows while the ⌘K menu is open, from 0 to 1. |
| `cell`, `glyph`, `list-row`, `menu-row`                             | `[advanced]`        | The sizes of a panel cell, a glyph, a row and a menu row, in points. |
| `column-gap`, `row-gap`, `padding`, `list-row-gap`, `menu-padding`  | `[advanced]`        | The gaps and paddings in points.                       |
| `window-corner`, `media-corner`, `mark-corner`                      | `[advanced]`        | The corners of a window, a picture and a corner mark.  |
| `title`, `body`, `detail`, `input`                                  | `[advanced]`        | The sizes of the text in points.                       |
| `grow`, `shrink`, `move`, `fade-in`, `fade-out`, `press`, `settle`  | `[advanced]`        | The time of each motion in seconds.                    |
| `grow-bounce`, `move-bounce`, `press-bounce`                        | `[advanced]`        | The bounce of a grow, a move and a press, from 0 to 1. |
| `pressed-scale`, `lifted-scale`, `focused-scale`                    | `[advanced]`        | The scale of a card in each state.                     |
| `backdrop-blur`, `halo-size`, `halo-padding`, `card-shadow-size`    | `[advanced]`        | The blur of the backdrop, how far its halo and the shadow reach. |
| `backdrop-ease`, `halo-roundness`, `halo-inset`                     | `[advanced]`        | How slowly the blur starts across the halo, how fast its corner rounds, and how far under the tiles it reaches full strength. |

A value that follows another follows the exact one too: an exact `solid` gives `on-solid` a colour that reads on it.
