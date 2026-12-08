# Get spots in the Store

The Store shows the spots you have, where they come from, and new ones to install.

To open the Store, press the Store card, choose Look in the Store for … at the end of a search, or run `openspot store open`.

## Install a spot

Under Stores in the sidebar, the Openspot store holds the spots that come with the app. Each folder or GitHub link you
added follows it.

1. In the sidebar, choose a store under Stores.
2. Click a spot. Its page shows its card, its readme, and what it uses, runs by itself and can also do.
3. Click Install.

Openspot copies the spot at once, because its page is the review.
[The review before an add](../../TRUST.md#the-review-before-an-add) says what the page shows.

### Install from a card

When you click Install on a card, or drag a spot onto My spots, the spot's page opens over the list. Nothing is copied
until you click Install there. While you drag, My spots says Drop to install.

### Install a spot whose id you already have

When you install a spot whose id you already have, Openspot asks, as Finder does:

- Replace moves yours to the Trash.
- Keep Both installs the new one under a new id, such as `ports-2`.
- Cancel leaves both as they are.

Your spot's data stays either way.

## Browse a store

You rarely know the name of a spot you haven't seen. A store shows each spot as the card of its first sample, or as its
icon if it draws no card.

- To search a store, type a spot's name or what you want to do, such as "keep my Mac awake". When nothing matches, the
  Store names each other store that has a match.
- To narrow the chosen place, type in the search at the top of the sidebar. Back and Forward step through the places
  and pages you opened, as in Settings.
- To see a spot at another size, use the size switch above its card. It shows each size the spot draws, from 1×1 to
  4×2, and its open sheet. Clicking the card also opens the sheet.
- To see other samples, use the sample menu, or ‹ and ›. Samples hold made-up data, and showing them runs none of the
  spot's code.
- A spot's page lists its files under Files. To show one in Finder, click it.

## Manage a spot you have

Once a spot is yours, the Store is also where you look after it. My spots holds each spot you have, under Updates, Yours
and Comes with Openspot. A spot's page says Installed, or Comes with Openspot, and Open opens its sheet. Its ⋯ menu
holds Settings, Show in Finder and Remove, as does the spot in My spots.

### Update a spot

A spot you installed updates from its store until you edit it. The Store shows the date of its version, such as
"Updated 3 Nov".

When a newer version waits for your yes, Update appears on the spot's page. It names only what the new version adds.

### Go back to the store's version

Once you edit a spot, the Store says "Edited, updates paused". To go back to the store's version, choose Revert… in the
⋯ menu. It asks before it moves your copy to the Trash. The spot's data stays.

### Share a link to a spot

Copy Link, in the ⋯ menu, copies the link to an `openspot.sh` page for the spot. The page opens the spot in Openspot,
or offers the download on a Mac without it. Only a spot from the Openspot store, or from a GitHub link to one `.spot`
folder, has Copy Link.

## Add a store

The Openspot store isn't the only one. A friend or a team can keep their spots in a GitHub repository.

To add a store, click Add Store… and paste a link to a public GitHub repository, such as
`github.com/celishq/openspot/tree/main/examples`.

- The store holds every `.spot` folder in the repository, at any depth, or only those under the folder the link names.
- When the Store opens, Openspot checks for a new commit, at most once an hour. It keeps the last copy, so the store
  works offline.
- A spot with a view that its store didn't build needs the Command Line Tools. On a Mac without them, its page says so.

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
`store get`, `store update`, `store revert`, `store add`, `store remove` and `store open`.
