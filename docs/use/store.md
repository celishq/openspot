# Get spots in the Store

The Store shows the spots you can install. It's under Openspot Store in the sidebar of the Manage window, which opens
beside the panel in Arrange.

To open it, press the Store card, choose "Look in the Store" at the end of a search, or run `openspot store open`. Each
opens Arrange at Openspot Store.

1. Choose Openspot Store in the sidebar. It holds the spots of Openspot, which ship with the app, then those of each folder or
   GitHub link you added.
2. Click a spot. The inspector at the right shows its card, where it comes from and who signed it. Double-click the spot,
   or click Open Page, for its page: its readme, and what it uses, runs by itself and can also do.
3. Click Get. Openspot copies the spot at once, because its page is the review. Or drag the spot onto the panel: it
   installs the same way and lands on the slot under the pointer.

## Browse a store

- A store shows each spot as the card of its first sample, or as its icon if it draws no card.
- The search at the top of the window takes a spot's name or what you want to do, such as "keep my Mac awake". It
  searches your spots, the Store and each row of Settings.
- The view switch shows the spots as icons, as a list with columns, or as a gallery of one large card above a strip of
  the others. Each place keeps its own view. Group By sorts them by Location or by On the Panel.
- A double-click opens a spot's page in place, and Back returns to the spots.
- Above a spot's card, the size switch shows it at each size it draws, from 1×1 to 4×2, and as its open sheet. Clicking
  the card also opens the sheet.
- The sample menu, or ‹ and ›, shows the spot's other samples. Samples hold made-up data, and showing them runs none of
  the spot's code.
- Show Files lists the spot's files. Click one to show it in Finder.

## Manage a spot you have

- Choose it in Installed, double-click it, then choose About. Its page says Installed, or Comes with Openspot. Open opens its sheet. The ⋯ menu holds
  Settings, Show in Finder and Remove.
- Updates, in the sidebar, lists each spot whose newer version waits for your yes. Update names only what the new
  version adds, and Update All updates each one.
- Revert… appears in the menu when you've edited the spot. It asks before it moves your copy to the Trash.
- Copy Link copies the link to an `openspot.sh` page for the spot. It's in the ⋯ menu of a spot from the Openspot store,
  or from a GitHub link to one `.spot` folder. The page opens the spot in Openspot, or offers the download on a Mac
  without it.

## Import spots from a folder or a link

The Store shows only the spots of Openspot. To get spots from anywhere else, use the Import spot:

1. Search for Import and press Return.
2. Type a folder, or a link to a public GitHub repository, such as `github.com/celishq/openspot/tree/main/examples`.
   You can drag a folder into the field.
3. Press Find Spots (`⌘⏎`). Import lists every `.spot` folder in it, at any depth, or only those under the folder the
   link names.
4. Press Return on a spot to open its page in the Manage window, where Install is the review. Or press Install All
   (`⇧⌘⏎`) to install each one at once.

- Openspot installs only a spot that someone signed. A spot Install All couldn't install stays in the list.
- Openspot keeps the folder or the link, so it updates the spots you installed from it. It checks a link for a new
  commit at most once an hour, and keeps the last copy, so it works offline.
- A spot with a view that its author didn't build needs the Command Line Tools. On a Mac without them, its page says
  so.

## Open the Store from a link

| Link                                | Opens                                                        |
| ----------------------------------- | ------------------------------------------------------------ |
| `openspot://store/<id>`             | The page of a spot.                                          |
| `openspot://store?search=<words>`   | The Store with the words in its search.                      |
| `openspot://spot/<id>`              | The panel on a spot of yours.                                |
| `openspot://install?from=<link>`    | The page of one spot, fetched from an https address of a `.spot` file or a GitHub link to a `.spot` folder. Nothing is copied until you press Install. |

The Nightly build takes the same links, starting with `openspot-nightly://`.

Everything you do in the Store is also a command, so an agent can do it too: `openspot store list`, `store get`,
`store update`, `store revert`, `store add`, `store remove` and `store open`.
