# Get spots in the Store

The Store shows the spots you have, where they come from, and new ones to install.

To open it, press the Store card, choose "Look in the Store" at the end of a search, or run `openspot store open`.

1. Choose a place in the sidebar. My spots holds each spot you have, under Updates, Yours and Comes with Openspot.
   Under Stores come Openspot, the spots that ship with the app, then each folder or GitHub link you added.
2. Click a spot. Its page shows its card, its readme, and what it uses, runs by itself and can also do.
3. Press Install. The spot is copied at once, since its page is the review.

## Browse a store

- A store shows each spot as the card of its first sample, or as its icon when it draws no card.
- The search of a store takes the name of a spot or what you want to do, such as "keep my Mac awake". When nothing
  matches, it names each other store that has a match.
- The search at the top of the sidebar keeps only the spots of the chosen place that match. Back and forward step
  through the places and pages you opened, as in Settings.
- Above a spot's card, the size switch shows it at each size it draws, from 1×1 to 4×2, and as its open sheet. A click
  on the card also opens the sheet.
- The sample menu, or ‹ and ›, shows the spot's other samples. Samples hold made-up data, and showing them runs none of
  the spot's code.
- Show Files lists the spot's files. Click one to show it in Finder.

## Install from a card

Install on a card, or a drag onto My spots, opens the spot's page over the list. Nothing is copied until you press
Install there. While you drag, My spots says Drop to install.

## Manage a spot you have

- Its page says Installed, or Comes with Openspot. Open opens its sheet. The ⋯ menu holds Settings, Show in Finder and
  Remove, and a row of My spots has the same menu.
- Update shows when a newer version waits for your yes. It names only what the new version adds.
- Revert… shows in the menu when you edited the spot. It asks before it moves your copy to the Trash.
- Copy Link, in the ⋯ menu of a spot of the Openspot store or of a GitHub link to one `.spot` folder, copies an
  `openspot.sh` page. The page opens the spot in Openspot, or offers the download on a Mac without it.

## Add a store

Add Store… takes a link to a public GitHub repository, such as `github.com/celishq/openspot/tree/main/examples`.

- The store holds each `.spot` folder of the repository at any depth, or only those under the folder the link names.
- Openspot checks it for a new commit at most once an hour, when the Store opens. It keeps the last copy, so the store
  works offline.
- A spot with a view that its store didn't build needs the Command Line Tools. On a Mac without them, its page says so.

## Open the Store from a link

| Link                                | Opens                                                        |
| ----------------------------------- | ------------------------------------------------------------ |
| `openspot://store/<id>`             | The page of a spot.                                          |
| `openspot://store?search=<words>`   | The Store with the words in its search.                      |
| `openspot://spot/<id>`              | The panel on a spot of yours.                                |
| `openspot://install?from=<link>`    | The page of one spot, fetched from an https address of a `.spot` file or a GitHub link to a `.spot` folder. Nothing is copied until you press Install. |

The Nightly build takes the same links as `openspot-nightly://`.

Each act of the Store is also a command, so an agent can do it: `openspot store list`, `store get`, `store update`,
`store revert`, `store add`, `store remove` and `store open`.
