# Arrange the panel

Choose which spots sit on the panel, where the panel opens, and where else a spot shows.

## Arrange your spots

1. Press `⌘K` on a card and choose Arrange, press the Spots card, or run `openspot panel edit`. The panel moves to the
   middle of the screen and the screen dims. Your spots that are off the panel sit on its left, sorted by name, and the
   spots of the Openspot Store sit on its right.
2. To show only some spots, type in the field at the top. It filters both sides.
3. Drag a spot onto a free slot to pin it there. Drag a card off the panel to take it off. Drop a spot on a card to swap
   the two. Drag a store spot onto the panel or onto your spots, or click it, to see its About page and install it.
4. Click ✓ or press Esc to finish. The panel goes back to its place.

- A spot you pick up takes the size of the slot it lands in.
- Point at one of your spots to show + at its corner, which adds it to the first free place on the panel. Right-click it for Settings, Show in Finder and Move to Trash. Point at a store card for its Install mark.
- Pack, under the panel, moves each card up into the gaps. `⌘Z` takes back your last change.
- The 4 / 6 / 8 switch sets the number of columns. The panel has 7 rows.
- Open the Store, at the bottom, opens the Store.

## Make a quick change

Hold `⌘` and move the pointer over the panel.

- Drag a card to move it. Click its − to take it off.
- Each free slot shows a +. Click it to choose a spot that's off the panel. Type to narrow the list, then press Return
  to pin the spot there.
- The hint shows how many of your spots are off the panel.
- Release `⌘` to finish.

A spot stays where you drop it. Dropping it on a smaller space shrinks the card to fit, and a bigger card pushes the
others along. A spot with no room counts as off the panel, and you can still find it by search.

## Find and add spots

- Type `/spots` to list all your spots, with those off the panel first.
- `⌘K` Add to panel, on a spot that search finds or on an item of `/spots`, puts the spot at the top of the panel. From a
  search, it also clears the search and selects the card, as `openspot panel top <id> --select` does.
- Your spots start off the panel, so new ones don't crowd it. But New spot, and an install from the Store, put the spot
  at the top of the panel at its own size.
- The card of a spot you add shows New in its top-right corner until you use it, or until you next close the panel with
  its card in view.
- Each spot that comes with Openspot is on, and search finds it. Only the ones Openspot starts with sit on the panel.

## Move the panel

Drag the panel by the empty space between the cards, by the search field while it's empty, or by the dots above the
field. The dots show while the pointer is over a part of the field that moves the panel.

While you drag, two dashed lines mark where the panel's sides would be if it were centered. Near the middle, the panel
snaps between them and the lines light up. It stays there until you move the pointer well away.

From then on, the panel opens at its new place. To center it again, search for Reset Panel Position and press Return.

## Choose where a spot shows

A spot's page in Settings can put the spot in the menu bar, in a window or in a float, if the spot offers that place.

- A float shows the spot in a small window at the pointer. A shortcut or a shake opens it, and it stays while you work
  in other apps.
- A window opens the sheet in a normal window that you can move, resize and close.
- A spot that adds actions to the menu of a link, text or a file has a Context Menu switch on its page. For example, Links
  adds Add to Links. Turn the switch off, and those actions leave every such menu while the spot stays on.

## Order the search

A match in an item's title shows above a match in its subtitle or keywords. Among matches of the same kind, items from a
spot higher in the search order show first.

Links and Snippets start at the top, Spots among the rest, and Openspot's own Settings at the bottom. Spots
finds your spots by name. A spot that shows only in search, such as System Settings, shows its items but not itself.

- `openspot search order <id>...` sets the order.
- The Spot in Search switch, under Where It Shows in a spot's Settings, keeps the spot and its items out of search, as
  `openspot search off <id>` does.
- Items in Search keeps only the spot's items out, and search still finds the spot by name. Emojis & Symbols starts this
  way.
- As you type more letters, the items already shown keep their places. Only the items that no longer match go away.

### Hide one item

Select the item and choose Hide from Search in its `⌘K` menu. The item stays in its own spot. To undo, click the
notification or press `⌥⌘O`.

The spot's Settings list each hidden item under Hidden from Search, where Show in Search brings it back.
`openspot search hide <id> <run>` and `openspot search unhide <id> <run>` do the same.

## Rename a slash command

To rename or remove a slash command, or to keep a spot out of search, edit `~/.config/openspot/config.toml`. Here
`/note` becomes `/n`, Notes leaves the search, and the emoji show in it:

```toml
[[spots]]
id = "notes"
search = false
commands = { note = "n" }

[[spots]]
id = "emoji"
search-items = true
```

- `search-items = false` keeps only a spot's items out of search.
- An empty name, `""`, removes a command.
