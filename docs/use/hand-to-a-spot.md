# Hand what you work on to a spot

When you open the panel, what you're working on shows as attachments to the right of the search field.

The attachments come from three spots: Active App, Clipboard and Files. Active App shows the app in front, and Tab
reads what you work on there: the files you selected in Finder, the text you selected, or else your browser's front
tab. Files shows a new download or screenshot. Nothing happens to them until you press Tab.

To hand an attachment to a spot, press Tab, choose an action, and press Return.

| Key        | Does                                                                                  |
| ---------- | ------------------------------------------------------------------------------------- |
| Tab        | Opens the attachment's menu: its preview, then each action that takes it. Press Tab again for the next attachment. |
| `⇧` Tab    | Goes to the attachment before.                                                        |
| Return     | Runs the selected action with the attachment. Until you choose another action, it copies the attachment. |
| `⌘` Return | Pastes the attachment into the app you were in.                                       |
| `⌘,`       | Opens the Settings of the spot that gave the attachment.                              |
| Esc        | Closes the menu and brings back the panel. A second Esc closes the panel.             |

- A right click or a force click on the attachments opens the same menu.
- To filter the actions in the menu, type.
- When your text starts with `/`, Tab completes the slash command instead.
- An attachment shows only when a spot takes it. Clipboard shows what you copied in the last 2 minutes, and the copy
  before it as a second attachment.
- Files shows a new download, screenshot or file in a watched folder for 2 minutes. Its Settings choose the folders.

## Act on an attachment

Each kind of attachment comes with actions of its own:

- A file comes with Copy, Show in Finder (`⌘R`), Copy Path (`⇧⌘C`), Open (`⌘O`) and Paste (`⌘` Return).
- A link comes with Copy URL and Open. Text or a colour comes with Copy.
- A copied picture has no Show in Finder, because its file is Openspot's own copy.
- Each menu ends with Settings (`⌘,`), which opens the Settings of the spot that gave the attachment.

A file in Files, the Timeline or the search gets the same actions in its `⌘K` menu, after its own.

## Show beside the search field

You may not want some attachments at all, such as each new download. Each spot that gives attachments has a page in
Settings. To hide or show its attachment, use the Search Field switch under Where It Shows on that page. Permissions, on
the same page, shows whether macOS lets Openspot read what the spot needs.

To open that page, press `⌘,` on an attachment. On an attachment that Openspot isn't allowed to read yet, Return opens it
too.

## Put an action first

When you always do the same thing with a kind of file, you shouldn't have to pick it each time. You can choose which
action Return runs for each type, such as every image.

- To run the selected action and put it first, hold `⌥` and press Return. While you hold `⌥`, the action reads Always first.
  Next time, Return runs it.
- To move an action for that type, drag it up or down in the menu.
- To see the order of each type, open Settings › Context Menu and choose the type at the top. Drag an action to move
  it. Reset Order gives a type back the order it had.
- A type with no order of its own, such as Images, shows the order of Files until you move one of its actions.

The order is stored in `~/.config/openspot/config.toml`. A type with no line of its own, such as `image`, uses the line
of `file`, and `*` stands for every other action:

```toml
[action-order]
file = ["openspot/things.file", "openspot/things.reveal", "openspot/things.path", "openspot/things.open", "openspot/things.paste", "*"]
link = ["openspot/things.url", "openspot/things.link", "*"]
```

## Read another browser

Your browser may not be on Active App's list yet. Active App reads the tabs of Safari, Safari Technology Preview,
Google Chrome, Google Chrome Canary, Arc, Brave, Microsoft Edge, Vivaldi and Opera. To read another browser, add its
bundle ID and its family, `chromium` or `safari`, to `~/.config/openspot/config.toml`:

```toml
[browsers]
"company.thebrowser.dia" = "chromium"
"com.kagi.kagimacOS" = "safari"
```

Openspot reads a browser of the Chromium family as it reads Chrome, and one of the Safari family as it reads Safari. A
line for a browser that Openspot already reads changes its family.
