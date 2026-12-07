# Hand what you work on to a spot

When you open the panel, what you're working on shows as attachments to the right of the search field. Press Tab to hand
one to a spot.

The attachments come from Active App and Clipboard. Active App shows the app in front, and Tab reads what you work on
there: the files you selected in Finder, the text you selected, or else your browser's front tab. Nothing happens until you
press Tab.

| Key        | Does                                                                                  |
| ---------- | ------------------------------------------------------------------------------------- |
| Tab        | Opens the attachment's menu: its preview, then each action that takes it. Press Tab again for the next attachment. |
| `⇧` Tab    | Goes to the attachment before.                                                        |
| Return     | Runs the selected action with the attachment. Until you choose another action, it copies the attachment. |
| `⌘` Return | Pastes the attachment into the app you were in.                                       |
| `⌘,`       | Opens the Settings of the spot that gave the attachment.                              |
| Esc        | Closes the menu and brings back the panel. A second Esc closes the panel.             |

- A right click or a force click on the attachments opens the same menu.
- Type to filter the actions in the menu.
- If your text starts with `/`, Tab completes the slash command instead.
- An attachment shows only when a spot takes it. Clipboard shows what you copied in the last 2 minutes, and the copy before it
  as a second attachment.

## The actions of each attachment

- A file comes with Copy, Show in Finder (`⌘R`), Copy Path (`⇧⌘C`), Open (`⌘O`) and Paste (`⌘` Return) first.
- A link comes with Copy URL and Open. Text or a colour comes with Copy.
- A copied picture has no Show in Finder, because its file is Openspot's own copy.
- Each menu ends with Settings (`⌘,`), which opens the Settings of the spot that gave the attachment.
- A file in Files, the Timeline or the search gets the same actions in its `⌘K` menu, after its own.

## Show beside the search field

Each spot that gives attachments has a page in Settings. On it, the Search Field switch under Where It Shows hides or shows its
attachment. Permissions shows whether macOS lets Openspot read what it needs.

To open that page, press `⌘,` on an attachment. Return opens it too, on an attachment that Openspot isn't allowed to read yet.

## Put an action first

- Hold `⌥` in the menu, and the selected action reads Always. Press `⌥` Return to run it and put it first for everything
  of that type, such as every image. Next time, Return runs it.
- To move an action for that type, drag it up or down in the menu.
- Settings › Context Menu shows the order of each type on its own tab. Drag an action, or use Move Up and Move Down. Reset
  Order gives a type back the order it had.
- A type with no order of its own, such as Images, shows the order of Files until you move one of its actions.

The order is stored in `~/.config/openspot/config.toml`. A type with no line of its own, such as `image`, uses the line
of `file`, and `*` stands for every other action:

```toml
[action-order]
file = ["openspot/things.file", "openspot/things.reveal", "openspot/things.path", "openspot/things.open", "openspot/things.paste", "*"]
link = ["openspot/things.url", "openspot/things.link", "*"]
```

## Read another browser

Active App reads the tabs of Safari, Safari Technology Preview, Google Chrome, Google Chrome Canary, Arc, Brave, Microsoft Edge,
Vivaldi and Opera. To read another browser, add its bundle ID and its family, `chromium` or `safari`, to
`~/.config/openspot/config.toml`:

```toml
[browsers]
"company.thebrowser.dia" = "chromium"
"com.kagi.kagimacOS" = "safari"
```

Openspot reads a browser of the Chromium family as it reads Chrome, and one of the Safari family as it reads Safari. A
line for a browser that Openspot already reads changes its family.
