# Use the keys of a spot

Every spot answers to the same keys, so you learn them once. A key does the same on a card, an item or an attachment. Return does the main action, and `⌘` Return pastes into the
app you were in. Adding `⇧` widens a key, so `⇧⌘Y` opens the whole Timeline and `⇧⌘C` copies a path or a link. No spot
uses these keys for anything else.

| Key        | Does                                                                          |
| ---------- | ----------------------------------------------------------------------------- |
| Return     | Runs the spot's main action and closes the panel, or opens its sheet.        |
| `⌘,`       | Opens the spot's page in Settings: its settings, its shortcuts, where it shows and what it uses. |
| `⌘Y`       | Opens the Timeline with `spot:<id>` typed, to show what the spot kept. Delete it to see every spot. On the Clipboard card, it opens Clipboard History. |
| `⇧⌘Y`      | Opens the Timeline, whatever card is selected. It's the Timeline's own shortcut. Settings keeps `⇧⌘` keys for your apps, so to set it again, run `openspot setting set --spot openspot/timeline open cmd+shift+y`. |
| `⌘P`       | Shows the whole text, picture, file or link of the selected item of a sheet. Page Up and Page Down (`fn` ↑ and `fn` ↓), or the trackpad, scroll long text. |
| `⌘N`       | Makes a new entry, such as a link, in a spot that keeps them. It's also the first item of the sheet. |
| `⌘K`       | Opens the menu of all actions.                                                |

## Run a spot

To run a spot, press its card, or select it and press Return. Its shortcut, a click in the menu bar and its slash
command do the same.

- When Return runs an action instead of opening the sheet, Open in the `⌘K` menu shows the sheet.
- A card with a lock can't run yet. When you press it, the panel asks you for what it needs. See
  [Let a spot use what it needs](change-settings.md#let-a-spot-use-what-it-needs).

## Open the menu of actions

To see every action of a card or an item, press `⌘K`, right-click it, or force click it.

A card's menu has three groups, with a line between them:

1. Use it: Open, the spot's first four actions, Stop while it runs, and Timeline.
2. Change or share it: Settings, Edit and Share.
3. Take it away: Add to Panel or Remove from Panel, then Move to Trash.

Other spots can add up to three actions each, under their own names, above the last group, while the menu has room. To take a spot's actions out,
turn off [Context Menu](the-panel.md#choose-where-a-spot-shows) on its page.

To find the rest, such as Change Icon and Remove from Store, type in the menu.

## Change or remove a spot

- To change a spot, choose Edit in its `⌘K` menu. Edit copies a prompt that sends your coding agent to the spot's file.
  You change a spot there, not in its Settings.
- To remove a spot, choose Move to Trash, or press `⌘⌫`. The spot goes at once, and its folder goes to the Trash when
  the toast ends. Its data and settings stay, so the spot has them again if you reinstall it.
- A spot that comes with Openspot is always on, and has no Edit or Move to Trash. To take it off the panel, click its −
  in Arrange.

## Undo a deletion

An action that deletes, such as Delete in Links, waits behind a toast for 5 seconds. To undo it, or to put back a
spot you moved to the Trash, click the toast or press `⌥⌘O`.

To change how long the toast waits, choose 5, 10, 20 or 30 seconds in Settings › General › Time to undo.

## Come back to where you were

The panel keeps your place when you click outside it, such as to copy something from another app. When you open it again within 90 seconds, you're back on the same sheet of the same spot, with
your text selected so you can type over it. After 90 seconds, it opens on an empty search.

To change that time, choose 30 seconds, 90 seconds, 5 minutes or 1 hour in Settings › General › Keep your place.

| Key        | Does                                                                          |
| ---------- | ----------------------------------------------------------------------------- |
| Esc        | Goes back one level: clears the text, then the sheet before, then the panel. On an empty panel it closes it. |
| `⌘W`       | Closes the panel from anywhere. The next open starts on an empty search.      |
| `⌘[`, `⌘]` | Goes back or forward a sheet within what you're doing.                        |
| `⇧⌘[`      | Brings back what you did before, one session at a time, from a sheet or the panel. |
| `⇧⌘]`      | Goes to the session after, and past the newest one back to the panel.          |

### What keeps your place

- Esc and `⌘W` end what you were doing, so the next open starts clean.
- A click outside, the panel's shortcut, and an action that closes the panel, such as a paste, keep your place.
- A spot's own shortcut opens that spot, not the place where you left off.

### What counts as a session

A session counts when you ran something in it, or stayed on its sheet for 2 seconds. Two sessions of the same sheet in a
row count once. The Timeline keeps your sessions, so `⇧⌘[` reaches them even after Openspot restarts.
