# Arrange the panel

You choose which spots sit on the panel, where the panel opens, and where else a spot shows.

<img src="../images/panel.png" alt="The Openspot panel: a search field over an Agents card with usage limits and tasks, the System card, and small cards for the weather, Focus, coffee and the date" width="469">

## Arrange your spots

The Hub window shows every spot you have beside the panel, so you can choose what sits on it.

1. To open it, search for Arrange, press the Spots card, or run `openspot panel edit --tab spots`.
   The Hub window opens at the list of your spots, and the panel moves into the pane at its right.
2. To find a spot, type in the search field at the top of the window.
3. To put a spot on the panel, choose it and press Space, or choose Add to Panel in its ⋯ menu. You can also drag a row,
   or a tile's card, onto the slot you want. To fill a free slot, click its +, type to narrow the spots that are off
   the panel, and press Return. To take a spot off, press Space again, choose Remove from Panel, or drag its card onto
   the list. To move a card, drag it.
4. To finish, close the window or press `⌘W`. The panel goes back to its place.

- The list holds your spots under On the Panel and Off the Panel. Click a section's title to fold it.
- Press `⌘K` on a row, or click ⋯ in the toolbar, for Settings, Show in Finder and Move to Trash.
- Pack, in the toolbar over the panel, moves each card up into the gaps. `⌘Z` takes back your last change.
- The 4 / 6 / 8 switch, in the same toolbar, sets the number of columns. The panel has 7 rows.
- While the Hub is open, the panel key brings the window to the front.
- The Hub spot, and `openspot panel edit` with no tab, open the Hub at the tab you left it on.
- The list ends with the Store's spots you don't have yet.
- In the list, `↑` and `↓` move, `⌘F` finds, `⌘1` shows the list and `⌘2` the grid, and `⌘⌫` moves the spot to the
  Trash. Settings is always a list.

## Make a quick change

To change the panel without the Hub, hold `⌘` and move the pointer over the panel. When you release `⌘`, you're done.

- To move a card, drag it. To take it off, click its −.
- The hint shows how many of your spots are off the panel.

A spot stays where you drop it. When you drop it on a smaller space, the card shrinks to fit, and a bigger card pushes
the others along. A spot with no room counts as off the panel, and search still finds it.

## Add a spot to the panel

Your spots start off the panel, so new ones don't crowd it. Search still finds each of them.

- To list all your spots, type `/spots`. The spots that are off the panel come first.
- To put a spot at the top of the panel, find it in search or in `/spots`, then choose Add to Panel in its `⌘K` menu.
  From a search, it also clears the search and selects the card.
- To take a spot off the panel, choose Remove from Panel in the `⌘K` menu of its card or of its row in the Hub.
- A spot you make with New spot, or install from the Store, goes to the top of the panel at its own size.
- The card of a spot you add shows New in its top-right corner until you use it, or until you close the panel with its
  card in view.
- Each spot that comes with Openspot is on, and search finds it. Only the ones Openspot starts with sit on the panel.

## Answer an alert

A program, such as a coding agent or a script, can ask or tell you something. Its alert shows on the Alerts card,
first on the panel. With no alert, the card takes no room. While you select it, the hint shows how much time is left
and who sent the alert.

- To answer, click one of its buttons. Or select the card and press Return for the main button, the last one, or `⌫`
  for the other one. The hint shows each key.
- To answer an alert with fields, click a button, fill in the form that opens, then click Save.
- To dismiss an alert with no buttons, select it and press `⌫`, or click Dismiss.
- When more than one alert waits, dots show under the card. Press `←` or `→`, swipe with two fingers, or click a dot.
- To see every alert that waits, open Alerts from the search. Its sheet lists them, and says how to send one when none
  waits.
- When you take the card off the panel, a notification shows each alert that arrives. Click it to open the sheet.

An alert leaves when you answer or dismiss it, or when its time runs out. One that needs an answer also leaves when its
program stops. The Timeline keeps each alert and how it ended.
[`openspot alert`](../reference/commands-show.md#alert) sends one.

### Get alerts from anywhere

A server, a script or a service, such as a CI job, can send you an alert through a sender of your account. You need an
account; see Settings.

1. Open the Settings of Alerts, and click Add a Sender….
2. Type a name, such as CI, and click Save. The token shows once.
3. Click Copy Command, or press `⌘` Return, and run the command where the alerts come from:

```sh norun
curl -d 'title=Promote build 412 to production?
approve=Promote
reject=Cancel' https://api.openspot.sh/alerts/$TOKEN
```

Your Mac reads the alerts of your senders when you open the panel and every minute, and the Alerts card shows them as it
shows the others. An answer goes back to the sender, and the alert leaves each of your Macs. With the Notify switch of a
sender on, its alerts show a notification while the panel is closed.

- To stop a sender, select it in the Settings of Alerts and press `⌘⌫`.
- [`openspot alert sender`](../reference/commands-show.md#alert-sender-add) does the same from Terminal.

## Move the panel

To move the panel, drag it by the empty space between the cards,
by the search field while it's empty, or by the dots above the field. The dots show while the pointer is over a part of
the field that moves the panel.

While you drag, two dashed lines mark where the panel's sides would be if it were centered. Near the middle, the panel
snaps between them and the lines light up. It stays there until you move the pointer well away.

The panel then opens at its new place. To center it again, search for Reset Panel Position and press Return.

## Choose where a spot shows

A spot can also show in the menu bar or in a float, if it offers that place, such as a timer you want in sight while you
work. To choose, open the spot's page in Settings and turn on the place under Open It. Each place there, the Panel too,
holds its switch and its shortcut on one row.

To see a place before you turn it on, point at its row. Menu Bar shows the spot's icon in the menu bar, and Float
outlines where the float opens; click Try to open it. Search, Items in Search, Search Field and Context Menu show that
moment on the panel beside the page. Pointing changes nothing.

- A float shows the spot in a small window at the pointer. A shortcut or a shake opens it, and it stays while you work
  in other apps. To pick a row fast, hold the shortcut's modifier keys: each press of its last key moves down one row,
  and letting go runs the main action of the row. A hold with no extra press runs the first row after a moment.
- A spot that adds actions to the menu of a link, text or a file has a Context Menu switch on its page. For example,
  Links adds Add to Links. When you turn the switch off, those actions leave every such menu, and the spot stays on.

## Order the search

When several spots match what you type, you choose which comes first. A match in an item's title shows above a match in
its subtitle or keywords. Among matches of the same kind, items from a spot higher in the search order show first.

Links and Snippets start at the top, Spots among the rest, and Openspot's own Settings at the bottom. Spots finds your
spots by name. A spot that shows only in search, such as System Settings, shows its items but not itself.

- To set the order, run `openspot search order <id>...`.
- To keep a spot and its items out of search, turn off Spot in Search under Open It in its Settings.
  `openspot search off <id>` does the same.
- To keep only a spot's items out, turn off Items in Search. Search still finds the spot by name. Emojis & Symbols
  starts this way.
- As you type more letters, the items already shown keep their places. Only the items that no longer match go away.

### Hide one item

To hide an item from search, select it and choose Hide from Search in its `⌘K` menu. The item stays in its own spot. To
undo, click the notification or press `⌥⌘O`.

To bring it back later, go to Settings › General and click Show in Search under Hidden from Search, which lists all you've
hidden. A spot's own Settings list its hidden items too.
`openspot search hide <id> <run>` and `openspot search unhide <id> <run>` do the same.

## Rename a slash command

To rename or remove a slash command, edit `~/.config/openspot/config.toml`. The same file can keep a spot out of search,
or put its items in. Here `/note` becomes `/n`, Notes leaves the search, and the emoji show in it:

```toml
[[spots]]
id = "notes"
search = false
commands = { note = "n" }

[[spots]]
id = "emoji"
search-items = true
```

- To keep only a spot's items out of search, write `search-items = false`.
- To remove a command, give it an empty name, `""`.
