# Get spots in the Store

The Store shows the spots you can install. It's the second tab at the top of the list of the Library window, beside
Library, which holds your spots. A dot on its icon tells you that updates wait.

To open it, click its tab, press the Store card, choose "Look in the Store" at the end of a search, click See All beside
From the Store when no spot is chosen, or run `openspot store open`. Each opens the Store tab at its first spot.

1. Look through its sections: Featured, New, Updates when one waits, then More. It holds the spots of Openspot, which ship
   with the app, then those of each folder or GitHub link you added. A spot you have shows Installed, or Update.
2. Click a spot. Its details show its card in each size and sample, with its name and Get under it, then a few lines
   on what it does, what it can do, and who made and signed it.
3. Click Get. Openspot copies the spot at once, because its page is the review, and Get turns into Add to Panel or
   Remove from Panel. Or drag the spot, or its card, onto the panel: it installs the same way and lands on the slot under
   the pointer.

## Browse a store

- A store shows each spot as the card of its first sample, or as its icon if it draws no card.
- The search at the top of the list takes a spot's name or what you want to do, such as "keep my Mac awake". It
  searches the open tab, and the Library tab searches each row of Settings too. When the other tab also has matches,
  the list ends with a row such as "2 Results in the Store", which opens that tab with the same search.
- The View menu, at the top of the list, shows the spots as a list or as a grid. Its Group By sorts your spots into sections
  by Location or by On the Panel. To fold a section, click its arrow, or its title in the grid.
- Under a spot's card, the size switch shows it at each size it draws, from 1×1 to 4×2, and as its open sheet. Clicking
  the card also opens the sheet.
- The sample menu, or ‹ and ›, shows the spot's other samples. Samples hold made-up data, and showing them runs none of
  the spot's code.
- Show Files lists the spot's files. Click one to show it in Finder.

## Manage a spot you have

- Choose it in the list. Its details start with its card and its main button, Add to Panel or Remove from Panel, then
  show its settings, and Information, at the end, unfolds to show its author, version, signer and files. In the toolbar, ⋯ opens its menu, with
  Show in Store and Reset to Defaults.
- Updates, near the top of the list, lists each spot whose newer version waits for your yes. Update names only what the new
  version adds, and Update All updates each one.
- To act on several spots at once, ⌘-click or ⇧-click their rows. The details then offer Add to Panel, Remove from Panel,
  Update and Move to Trash, each when it fits at least one of them.
- Click an empty part of the list to choose no spot. The details then show each spot that needs you, with Allow…, the
  updates, with Update All, and a few spots from the Store, with Get.
- Revert… appears under Information when you've edited the spot. It asks before it moves your copy to the Trash.
- Copy Link copies the link to an `openspot.sh` page for the spot. It's in the ⋯ menu of a spot from the Openspot store,
  or from a GitHub link to one `.spot` folder. The page opens the spot in Openspot, or offers the download on a Mac
  without it.

## Import spots from a folder or a link

The Store shows only the spots of Openspot. To get spots from a folder, click Import… in the bar at the bottom of the Store tab's
list and choose the folder. To get spots from anywhere else, use the Import spot:

1. Search for Import and press Return.
2. Type a folder, or a link to a public GitHub repository, such as `github.com/celishq/openspot/tree/main/examples`.
   You can drag a folder into the field.
3. Press Find Spots (`⌘⏎`). Import lists every `.spot` folder in it, at any depth, or only those under the folder the
   link names.
4. Press Return on a spot to open its page in the Library window, where Install is the review. Or press Install All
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
