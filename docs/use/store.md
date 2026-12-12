# Get spots in the Store

The Store shows the spots you can install. It's the second tab at the top of the list of the Library window, beside
Library, which holds your spots. A dot on its icon tells you that updates wait.

To open the Store, click its tab, press the Store card, choose Look in the Store for … at the end of a search, click See
All beside From the Store when no spot is chosen, or run `openspot store open`. Each opens the Store tab at its first
spot.

## Install a spot

The Store holds the spots that people publish to the relay store, relay.openspot.sh, once an admin approves them. Those of
each folder you added follow them.

1. Look through its sections: Featured, New, Updates when one waits, then More. A spot you have shows Installed, or
   Update.
2. Click a spot. Its details show its card in each size and sample, with its name and Get under it, then a strip of
   its author, version, size and when it runs, then what it does and what it can do. To see who signed each version,
   click the author.
3. Click Get.

Openspot copies the spot at once, because its page is the review, and Get turns into Open in Library, which opens its page in the Library tab.
[The review before an add](../../TRUST.md#the-review-before-an-add) says what the page shows.

### Install by a drag

To install a spot and place it at once, drag the spot, or its card, onto the panel. It installs the same way, and lands
on the slot under the pointer.

### Install a spot whose id you already have

When you install a spot whose id you already have, Openspot asks, as Finder does:

- Replace moves yours to the Trash.
- Keep Both installs the new one under a new id, such as `ports-2`.
- Stop leaves both as they are.

Your spot's data stays either way.

## Browse a store

You rarely know the name of a spot you haven't seen. A store shows each spot as the card of its first sample, or as its
icon if it draws no card.

- To search, type a spot's name or what you want to do, such as "keep my Mac awake", in the search at the top of the
  list. It searches the open tab, and the Library tab searches each row of Settings too. When the other tab also has
  matches, the list ends with a row such as "2 Results in the Store", which opens that tab with the same search.
- To show the spots as a list or as a grid, use the View menu at the top of the list. Its Group By sorts your spots into
  sections by Location or by On the Panel. To fold a section, click its arrow, or its title in the grid.
- To see a spot at another size, use the size switch under its card. It shows each size the spot draws, from 1×1 to
  4×2, and its open sheet. Clicking the card also opens the sheet.
- To see other samples, use the sample menu, or ‹ and ›. Samples hold made-up data, and showing them runs none of the
  spot's code.
- The size under Size counts each file of the spot.

## Manage a spot you have

Once a spot is yours, the Library tab is where you look after it. Choose it in the list. Its details start with its card
and its name, then show its settings, and Open It, where the Panel switch puts it on the panel or takes it off. About,
at the end, shows its author, version and size. In the toolbar, ⋯ opens its menu, with Show in Store and Reset to Defaults.

- To act on several spots at once, ⌘-click or ⇧-click their rows. The details then offer Add to Panel, Remove from
  Panel, Update and Move to Trash, each when it fits at least one of them.
- To choose no spot, click an empty part of the list. The details then show each spot that needs you, with Allow…, the
  updates, and a few spots from the Store, with Get.

### Update a spot

To update a spot, choose Update on its row or its page. To update every spot that waits, choose Update All. A spot
you installed takes updates from its store until you edit it. The Store shows the date of its version, such as
"Updated 3 Nov".

When a newer version of a spot of the Store is approved, it's an update, but only when the same account that made
yours signed it, never someone else's copy. If it asks for nothing new, Openspot installs it quietly, as it does for
any store. If it asks for more, Update shows on that spot and waits for you. If the version changes after you look at
it, Openspot installs nothing and shows the spot again.

Updates, near the top of the list, lists each spot whose newer version waits for your yes. Update names only what the
new version adds, and Update All, beside the title of Updates, updates each one. A spot that updated keeps its row
until you open the Library again.

### Go back to the store's version

Once you edit a spot, the Store says "Edited, updates paused". To go back to the store's version, choose Revert… under
About. It asks before it moves your copy to the Trash. The spot's data stays.

### Share a link to a spot

Copy Link, in the ⋯ menu, copies the link to an `openspot.sh` page for the spot. The page opens the spot in Openspot,
or offers the download on a Mac without it. Only a spot from a GitHub link to one `.spot` folder has Copy Link.

## Import spots from a folder or a link

The relay store isn't the only one. A friend or a team can keep their spots in a folder, or share them on GitHub.

To get spots from a folder, a `.spot` file or a GitHub repository, click Import… in the bar at the bottom of the Store tab's
list:

- Choose Folder or Spot File… to pick a folder of spots or one `.spot` file. A folder adds its spots to the Store. A file
  opens its page, where Get is the review.
- Choose GitHub Repository… to paste a link to a public repository, and optionally a folder in it, then click Import.
  Openspot fetches its spots once and opens the page of the first one, where Get is the review. A link never installs
  a spot by itself.

A GitHub repository isn't a store. Openspot never checks it for a new commit, so a spot you import from it gets no
update. To take a newer version, import it again.

To open one `.spot` file, you can also drag it onto the Library window, or onto the panel.

You can also use the Import spot:

1. Search for Import and press Return.
2. Type a folder, or a link to a public GitHub repository, such as `github.com/celishq/openspot/tree/main/examples`.
   You can drag a folder into the field.
3. Press Find Spots (`⌘⏎`). For a folder, Import lists every `.spot` folder in it, at any depth. For a link, it opens
   the spots of the repository, or of the folder the link names, in the Store, where Get is the review.
4. Press Return on a spot to open its page in the Library window, where Install is the review. Or press Install All
   (`⇧⌘⏎`) to install each one at once.

- Openspot installs only a spot that someone signed. A spot Install All couldn't install stays in the list.
- Openspot keeps the folder, so it updates the spots you installed from it. It keeps no link.
- A spot with a view that its author didn't build needs the Command Line Tools. On a Mac without them, its page says
  so.

## Open the Store from a link

A link takes someone straight to a spot, or to a search in the Store.

| Link                                | Opens                                                        |
| ----------------------------------- | ------------------------------------------------------------ |
| `openspot://store/<id>`             | The page of a spot.                                          |
| `openspot://store?search=<words>`   | The Store with the words in its search.                      |
| `openspot://spot/<id>`              | The panel on a spot of yours.                                |
| `openspot://install?from=<link>`    | The page of one spot, from an https address of a `.spot` file or a GitHub link to a `.spot` folder. Nothing is copied until you click Install. |

The Nightly build takes the same links, starting with `openspot-nightly://`.

## Use the Store from Terminal

Everything you do in the Store is also a command, so your coding agent can do it too: `openspot store list`,
`store get`, `store update`, `store revert`, `store add`, `store remove` and `store open`. To import from GitHub, run
`openspot store open --file <link>`.
