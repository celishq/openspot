# Hand what you work on to a spot

When you open the panel, what you're working on shows beside the search field, as an attachment. To hand it to a spot, press
Tab, choose an action, and press Return.

Openspot reads nothing from the app in front until you press Tab.

## See what you can hand on

| Spot       | Its attachment                                                                              |
| ---------- | ------------------------------------------------------------------------------------------- |
| Active App | The files you selected in Finder, else the text you selected, else your browser's front tab. |
| Clipboard  | What you copied in the last 2 minutes, once you [turn Clipboard on](find-what-you-copied.md). |
| Files      | A download, a screenshot or a file that came to one of its folders in the last 2 minutes, or comes while the panel is open. Choose the folders in its Settings. |

To hand on a file from Files or from the search, use its `⌘K` menu.

## Move through the attachments

| Key        | Does                                                                 |
| ---------- | -------------------------------------------------------------------- |
| Tab, `⇧` Tab | Goes to the next attachment, or the one before.                    |
| Return     | Runs the selected action. Until you choose one, it copies the attachment. |
| `⌘` Return | Pastes the attachment into the app you were in.                      |
| Esc        | Goes back to the panel.                                              |

To find an action, type its name. When your text starts with `/`, Tab completes the slash command instead.

## Put an action first

To make an action the one that Return runs, select it, hold `⌥` and press Return. Openspot keeps the choice for that kind of
thing, such as links.

To change the whole order, open Settings › Context Menu, choose the kind at the top, and drag the actions. Reset Order takes
your changes back.

## Hide the attachments of a spot

To stop a spot from putting things beside the search field, press `⌘,` on its attachment, and turn off Offer in the
search field under Search.

## Read another browser

Active App reads the tabs of Safari, Chrome, Arc, Brave, Edge, Vivaldi and Opera. To add another browser, name it in the config
file; see [Browsers](../reference/config.md#browsers).
