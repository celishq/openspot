# Arrange the panel

Choose which spots sit on the panel, where the panel opens, and where else a spot shows.

## Arrange your spots

1. Press `⌘K` on a card and choose Arrange, press the Spots card, or run `openspot panel edit`. The panel moves to the
   middle of the screen, the screen dims, and your spots that are off the panel sit in columns on both sides, sorted by name.
2. Type in the field at the top to keep only the matches.
3. Drag a spot onto a free slot to pin it there. Drag a card off the panel to take it off. Drop a spot on a card to swap
   the two.
4. Press ✓ or Esc to finish. The panel goes back to its place.

- A spot you lift takes the size of the slot it lands in.
- The 4 / 6 / 8 switch sets the number of columns. The panel has 7 rows.
- Open the Store, at the bottom, opens the Store.

## Make a quick change

Hold `⌘` and move the pointer over the panel.

- Drag a card to move it. Its − takes it off.
- Each free slot shows a +. Click it to pick a spot that is off the panel. Type to narrow the list, and press Return to
  pin the spot there.
- The hint counts your spots that are off the panel.
- Release `⌘` to finish.

A spot stays in the cell you drop it in. A drop on a smaller hole shrinks the card to fit, and a bigger card pushes the
others on. A spot with no room is found by search, and counts as off the panel.

## Find and add spots

- Type `/spots` to list all your spots, the ones off the panel first.
- `⌘K` Add to panel, on a spot that search finds or on a row of `/spots`, puts the spot at the top of the panel. From a
  search, it also clears the search and selects the card, as `openspot panel top <id> --select` does.
- A spot of yours starts off the panel, so a new spot doesn't fill it. New spot and an install from the Store put the
  spot at the top of the panel, at its own size.
- The card of a spot you add shows New at its top-right corner until you use it, or until you next close the panel with
  its card in sight.
- Each spot that comes with Openspot is on, and search finds it. Only the ones Openspot starts with sit on the panel.

## Move the panel

Drag the panel by the empty space between the cards, by the search field while it is empty, or by the dots above the
field. The dots show while the pointer is over a part of the field that moves the panel.

While you drag, two dashed lines mark where the panel's sides would be at the middle of the screen. Near the middle, the
panel snaps between them, and the lines light up. It stays there until the pointer moves well away.

The panel opens at the new place from then on. To put it back in the middle, search for Reset Panel Position and press
Return.

## Choose where a spot shows

A spot's page in Settings can put it in the menu bar, in a window or in a float, when the spot offers that place.

- A float shows the spot in a small window at the pointer. A key or a shake opens it, and it stays while you work in
  other apps.
- A window opens the sheet in a normal window, which you move, resize and close.
- A spot that adds actions to the menu of a link, a text or a file has a Context Menu switch on its page, as RSS adds
  Add RSS feed. Turn it off, and those actions leave every such menu while the spot stays on.

## Order the search

A match in a row's title shows above a match in its subtitle or keywords. Among matches of the same kind, the rows of a
spot higher in the search order show first.

Links, Snippets and Shortcuts start at the top, Spots among the rest, and Openspot's own Settings at the bottom. Spots
finds your spots by their names. A spot that shows only in the search, such as System Settings, shows its rows and not
itself.

- `openspot search order <id>...` sets the order.
- The Spot in Search switch, under Where It Shows in a spot's Settings, keeps the spot and its rows out of the search,
  as `openspot search off <id>` does.
- Items in Search keeps only the spot's rows out, and search still finds the spot by its name. Emojis & Symbols starts
  this way.
- While you type more letters, the rows already shown keep their places. Only the ones that no longer match go.

### Hide one row

Select the row and choose Hide from Search in its `⌘K` menu. The row stays in its own spot. Click the notification or
press `⌥⌘O` to undo it.

The spot's Settings list each hidden row under Hidden from Search, where Show in Search puts it back.
`openspot search hide <id> <run>` and `openspot search unhide <id> <run>` do the same.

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

- `search-items = false` keeps only a spot's rows out of the search.
- `""` as the new word removes a command.
