# Use the keys of a spot

Every spot answers to the same keys, so you learn them once.

A key does the same thing on a card as on an item or an attachment. Return does the main action, and `⌘`
Return pastes into the app you were in. Adding `⇧` widens a key: `⇧⌘Y` opens the whole Timeline, and `⇧⌘C` copies a
path or a link. No spot uses these keys for anything else.

| Key        | Does                                                                          |
| ---------- | ----------------------------------------------------------------------------- |
| Return     | Runs the spot's one titled action and closes the panel, or opens its sheet.  |
| `⌘,`       | Opens Settings at the spot: its uses, its keys, each setting and its places. |
| `⌘Y`       | Opens the Timeline with `spot:<id>` typed, to show what the spot kept. Delete it to see every spot. On the Clipboard card, it opens Clipboard History. |
| `⇧⌘Y`      | Opens the Timeline, whatever card is selected. It's the Timeline's own shortcut, set in its Settings. |
| `⌘P`       | Shows the whole text, picture, file or link of the selected item of a sheet. Page Up and Page Down (`fn` ↑ and `fn` ↓), or the trackpad, scroll long text. |
| `⌘N`       | Makes a new entry, such as a link, in a spot that keeps them. It's also the first item of the sheet. |
| `⌘K`       | Opens the menu of all actions.                                                |

## Press, click and open the menu

- Pressing a card does the same as pressing Return. So do its shortcut, a click in the menu bar and its slash command.
- A right click or a force click on a card, or on an item of a sheet, does the same as `⌘K`.
- A card's ⌘K menu starts with the spot's own actions. Then come Settings, Edit and Change Icon, then Move to Trash.
- When Return runs a spot's action instead of opening its sheet, Open in its ⌘K menu shows the sheet.
- A card with a lock can't run yet. Press it, and the panel asks you for what it needs. See
  [Let a spot use what it needs](change-settings.md#let-a-spot-use-what-it-needs).

## Remove and undo

- Move to Trash, or `⌘⌫`, removes the spot at once. Its folder goes to the Trash when the message ends. To put it back,
  click the message or press `⌥⌘O`. Its data and settings stay, so the spot has them again if you reinstall it.
- An action that deletes, such as Delete in Links, waits behind a message for 10 seconds. To undo it, click the message
  or press `⌥⌘O`. To change that time, choose 5, 10, 20 or 30 seconds in Time to undo, in Settings › General.

## Install, update and edit

- If you install a spot whose id you already have, Openspot asks, as Finder does. Replace moves yours to the Trash.
  Keep Both installs the new one under a new id, such as `ports-2`. Stop leaves both as they are.
- A spot you installed updates from its store until you edit it; see
  [The review before an add](../../TRUST.md#the-review-before-an-add). The Store shows the date of its version, such as
  "Updated 3 Nov". Once you edit a spot, the Store says "Edited, updates paused". `openspot store revert` puts the
  store's version back, and the spot's data stays.
- Edit copies a prompt that sends an agent to the spot's file. You change a spot there, not in its Settings.
- A spot that comes with Openspot is always on, and has no Edit or Move to Trash. Its − in Arrange takes it off the
  panel.

## Come back to where you were

The panel keeps your place when you click outside it. Open it again within 90 seconds, and you're back on the same sheet
of the same spot, with your text selected so you can type over it. After 90 seconds, it opens on an empty search. To
change that time, choose 30 seconds, 90 seconds, 5 minutes or 1 hour in Keep your place, in Settings › General.

| Key        | Does                                                                          |
| ---------- | ----------------------------------------------------------------------------- |
| Esc        | Goes back one level: clears the text, then the sheet before, then the panel. On an empty panel it closes it. |
| `⌘W`       | Closes the panel from anywhere. The next open starts on an empty search.      |
| `⌘[`, `⌘]` | Goes back or forward a sheet within what you're doing.                        |
| `⇧⌘[`      | Brings back what you did before, one session at a time, from a sheet or the panel. |
| `⇧⌘]`      | Goes to the session after, and past the newest one back to the panel.          |

- Closing the panel with Esc or `⌘W` ends what you were doing, so the next open starts clean.
- A click outside, the panel's shortcut, and an action that closes the panel, such as a paste, keep your place.
- Opening a spot with its own shortcut starts on that spot, not where you left off.
- A session counts when you ran something in it or stayed on its sheet for 2 seconds. Two sessions of the same sheet in
  a row count once. The Timeline keeps them, so `⇧⌘[` reaches them even after Openspot restarts.
