# Use the keys of a spot

Every spot answers the same keys, so you learn them once.

A key does the same thing on a card and on a value, such as a row, an entry or an attachment card. Return does the main
action. `⌘` Return pastes into the app you were in. `⇧` widens the key of the same letter: `⇧⌘Y` opens the whole
Timeline, and `⇧⌘C` copies a path or a link. No spot uses these keys for anything else.

| Key        | Does                                                                          |
| ---------- | ----------------------------------------------------------------------------- |
| Return     | Runs the spot's one action that has a title and closes the panel, or opens its sheet. |
| `⌘,`       | Opens Settings at the spot: its uses, its keys, each setting and its places. |
| `⌘Y`       | Opens the Timeline with `spot:<id>` typed, to show what the spot kept. Delete the word to see every spot. |
| `⇧⌘Y`      | Opens the Timeline, whatever card is selected. It is the Timeline's own key, which its Settings change. |
| `⌘P`       | Peeks at the selected row of a sheet: its whole text, picture, file or link. Page Up and Page Down (`fn` ↑ and `fn` ↓), or the trackpad, scroll a long text. |
| `⌘N`       | Makes a new item in a spot that keeps them, such as a link. It is also the first row of the sheet. |
| `⌘K`       | Opens the menu of all actions.                                                |

## Press, click and open the menu

- A press of a card does what Return does. So do its key, a click in the menu bar and its slash command.
- A right click or a force click on a card, or on a row of a sheet, does what `⌘K` does.
- The ⌘K menu of a card starts with the spot's own actions. Then come Settings, Edit and Change Icon, then Move to Trash.
- When Return runs a spot's action, such as in Dictate, Open in its ⌘K menu shows its sheet.
- A card with a lock can't run yet. Press it, and the panel asks you for what it needs; see
  [Let a spot use what it needs](change-settings.md#let-a-spot-use-what-it-needs).

## Remove and undo

- Move to Trash, or `⌘⌫`, takes the spot off at once. Its folder goes to the Trash when the toast ends. Click the toast
  or press `⌥⌘O` to put it back. Its data and settings stay, so the spot has them again if you install it again.
- An action that deletes, such as Delete in Links, waits behind a toast for 10 seconds. Click the toast or press `⌥⌘O`
  to undo it. To change that time, choose 5, 10, 20 or 30 seconds in Time to undo, in the General section of Settings.

## Install, update and edit

- When you install a spot whose id you already have, Openspot asks, as Finder does. Replace moves yours to the Trash.
  Keep Both installs the new one under a new id, such as `ports-2`. Stop leaves both as they are.
- A spot you installed updates from its store while you leave its files as they came. The Store shows the day of its
  version, such as "Updated 3 Nov". An update that asks for a new use waits for your yes, and names only what it adds.
- Once you edit a spot, it takes no update, and the Store says "Edited, updates paused". `openspot store revert` moves
  your copy to the Trash and puts the store's version back. Its data stays.
- Edit copies a prompt that sends an agent to the spot's file. You change a spot there, not in its Settings.
- A spot that comes with Openspot is always on, and has no Edit and no Move to Trash. Its − in Arrange takes it off the
  panel.

## Come back to where you were

The panel keeps your place when you click outside it. Open it again within 90 seconds, and you're back on the same page
of the same spot, with your text selected so you can type over it. After 90 seconds it opens on an empty search. To
change that time, choose 30 seconds, 90 seconds, 5 minutes or 1 hour in Keep your place, in the General section of
Settings.

| Key        | Does                                                                          |
| ---------- | ----------------------------------------------------------------------------- |
| Esc        | Goes back one level: clears the text, then the page before, then the panel. On an empty panel it closes it. |
| `⌘W`       | Closes the panel from anywhere. The next open starts on an empty search.      |
| `⌘[`, `⌘]` | Goes back or forward a page within what you're doing.                         |
| `⇧⌘[`      | Brings back what you did before, one session at a time, from a page or the panel. |
| `⇧⌘]`      | Goes to the session after, and past the newest one back to the panel.          |

- Closing the panel with Esc or `⌘W` ends what you were doing, so the next open is clean.
- A click outside, the panel's key, and an action that closes the panel, such as a paste, keep your place.
- Opening a spot by its own key starts on that spot, not on the place you left.
- A session counts when you ran something in it or stayed on its page for 2 seconds. Two sessions of the same page in
  a row count once. The Timeline keeps them, so `⇧⌘[` reaches them after Openspot restarts too.
