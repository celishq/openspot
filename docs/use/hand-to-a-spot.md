# Hand what you work on to a spot

When you open the panel, what you work on shows as small cards on the right of the field. Press Tab to hand one to a
spot.

The cards come from Selection, Browser Tab and Clipboard, such as the files you selected in Finder. Nothing changes
until you press Tab.

| Key        | Does                                                                                  |
| ---------- | ------------------------------------------------------------------------------------- |
| Tab        | Opens the card's menu under it: its preview, then each action that takes it. Tab again turns to the next card. |
| `⇧` Tab    | Turns to the card before.                                                             |
| Return     | Runs the selected action with the card. It copies the card until you move to another action first. |
| `⌘` Return | Pastes the card into the app you were in.                                             |
| `⌘,`       | Opens the Settings of the spot that gave the card.                                    |
| Esc        | Closes the menu and brings back the panel. A second Esc closes the panel.             |

- A right click or a force click on the cards opens the same menu.
- Typing filters the actions of the menu.
- When the text starts with `/`, Tab completes the slash command instead.
- A card shows only when a spot takes it. Clipboard shows what you copied in the last 2 minutes, and the copy before it
  as a second card.

## The actions of each card

- A file comes with Copy, Show in Finder (`⌘R`), Copy Path (`⇧⌘C`), Open (`⌘O`) and Paste (`⌘` Return) first.
- A link comes with Copy URL and Open. A text or a colour comes with Copy.
- A copied picture has no Show in Finder, since its file is Openspot's own copy.
- Each menu ends with Settings (`⌘,`), which opens the Settings of the spot that gave the card.
- A file in Files, in the Timeline or in the search gets the same actions in its `⌘K` menu, after its own.

## Show beside the search field

Each card has a page in Settings. On it, the Search Field switch, under Where It Shows, hides or shows the card. Access
shows whether macOS lets Openspot read what it needs.

`⌘,` on a card opens that page. So does Return on a card that Openspot may not read yet.

## Put an action first

- Hold `⌥` in the menu, and the selected action reads Always. `⌥` Return runs it and puts it first for every thing of
  that type, such as every image. Return runs it next time.
- Drag an action up or down in the menu to move it for that type.
- Settings › Context Menu lists the order of each type on its own tab. Drag a row, or use Move Up and Move Down. Reset
  Order gives a type back the order it had.
- A type with no order of its own, such as Images, shows the order of Files until you move one of its actions.

The order sits in `~/.config/openspot/config.toml`. A type with no line of its own, such as `image`, takes the line of
`file`, and `*` holds every other action:

```toml
[action-order]
file = ["openspot/things.file", "openspot/things.reveal", "openspot/things.path", "openspot/things.open", "openspot/things.paste", "*"]
link = ["openspot/things.url", "openspot/things.link", "*"]
```

## Read another browser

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
