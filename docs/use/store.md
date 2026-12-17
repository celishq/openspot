# Get spots in the Store

The Store shows the spots you can install. It's the last tab of the Hub window, after Settings and Spots. A dot on its
icon tells you that updates wait.

To open the Store, click its tab, press the Store card, choose Look in the Store for … at the end of a search, click See
All beside From the Store when no spot is chosen, or run `openspot store open`.

## Install a spot

The Store holds the spots that people publish to the relay store, relay.openspot.sh, once an admin approves them, and
then the spots of each folder you added.

1. Look through its sections: Featured, New, Updates when one waits, then More. A spot you have shows Installed, or
   Update. A spot whose files differ from yours shows Get, even when its id is the same.
2. Click a spot. Its details show its card in each size and sample, with its name and Get under it, then a strip of
   its author, version, size and when it runs, then what it does and what it can do. To see who signed each version,
   click the author.
3. Click Get.

Openspot copies the spot at once, because its page is the review. Get turns into Open in Spots, which opens its page in
the Spots tab.
[The review before an add](../../TRUST.md#the-review-before-an-add) says what the page shows.

### Look at a spot file in Finder

To see what a `.spot` file holds before you open it, select it in Finder and press Space. Quick Look shows its card, who
signed it, what it can do and its readme, and runs none of its code. It works for a spot folder too.

Quick Look doesn't know which spots you have. To see that, and to install the spot, double-click the file.

### Install by a drag

To install a spot and place it at once, drag the spot, or its card, onto the panel. It lands on the slot under the
pointer, and the page you were on stays open.

If the spot has a warning, such as that it runs by itself, Openspot
[asks first](../../TRUST.md#an-install-from-a-store): Add installs it, Review opens its page, and Cancel sends the card
back.

### Install a spot whose id you already have

When you install a spot whose id you already have, Openspot asks, as Finder does:

- Replace moves yours to the Trash.
- Keep Both installs the new one under a new id, such as `ports-2`.
- Stop leaves both as they are.

Return replaces yours when the same account signed both, and keeps both when another account signed the new one.

To go back to an earlier version of a spot, or to add a fork of it, open its `.spot` file and click Get. A file shows Open
in Spots only when its files are the same as yours.

Your spot's data stays either way.

## Browse a store

You rarely know the name of a spot you haven't seen. A store shows each spot as the card of its first sample, or as its
icon if it draws no card.

- To search, type a spot's name or what you want to do, such as "keep my Mac awake", in the search at the top of the
  list. When another tab also has matches, the list ends with a row for the one with the most, such as "2 Results in
  the Store", which opens that tab with the same search.
- To show the spots as a list or as a grid, use the View menu at the top of the list. Its Group By sorts your spots into
  sections by Location or by On the Panel. To fold a section, click its arrow, or its title in the grid.
- To see a spot at another size, use the size switch under its card. It shows each size the spot draws, from 1×1 to
  4×2, and its open sheet. Clicking the card also opens the sheet.
- To see other samples, use the sample menu, or ‹ and ›. Samples hold made-up data, and showing them runs none of the
  spot's code. If a spot draws its card with its own code, you see a plain card until you install the spot.
- The size under Size counts each file of the spot.

## Manage a spot you have

Once a spot is yours, you look after it in the Spots tab. Choose it in the list to see its page:

- Its live card, which you can drag onto the panel. A spot that can't go on the panel, such as Clipboard, shows the
  search field it works from instead.
- Its name and its line, with Update or Allow… when one waits.
- Its settings, then Open It, where the Panel switch puts it on the panel or takes it off.
- About, which says what it does and what it can do, and shows its author with the author's chop, its version and date,
  and its size. To see who signed each version, click the author.
  A spot that comes with Openspot names Openspot as its author, and has no version of its own.

The toolbar holds Back, Forward and ⋯, and names the spot once you scroll past its card. ⋯ holds Show in Store and Reset
to Defaults.

- To act on several spots at once, ⌘-click or ⇧-click their rows. The details then offer Add to Panel, Remove from
  Panel, Update and Move to Trash, each when it fits at least one of them.
- To choose no spot, click an empty part of the list. The details then show each spot that needs you, with Allow…, the
  updates, and a few spots from the Store, with Get.

### Update a spot

To update a spot, choose Update on its row or its page. To update every spot that waits, choose Update All, beside the
title of Updates. A spot you installed from the Store takes updates until you edit it. The Store shows the date of its version, such as
"Updated 3 Nov".

An update that asks for nothing new installs quietly. One that asks for more waits under Updates, near the top of the
list, where Update names only what it adds. [Updates](../../TRUST.md#updates) says which versions count as an update.
If the version changes after you look at it, Openspot installs nothing and shows the spot again. A spot that updated
keeps its row until you open the Hub again.

Openspot tells you when your spots have updates. To update them all, click the notification.

### Hear back about a spot you publish

An admin reviews each spot you publish to the Store. Openspot tells you when they approve or reject it.

- The spot shows `!` in the Hub until you open its page.
- A rejection says why. Fix the spot and publish it again.
- To see what still waits for review, look at Your Releases on the panel.

### Go back to the store's version

Once you edit a spot, the Store says "Edited, updates paused". To go back to the store's version, choose Revert… under
About. It asks before it moves your copy to the Trash. The spot's data stays.

### Share a link to a spot

Copy Link, in the ⋯ menu, copies the link to an `openspot.sh` page for the spot. The page opens the spot in Openspot,
or offers the download on a Mac without it. Only a spot from a GitHub link to one `.spot` folder has Copy Link.

## Import spots from a folder or a link

The relay store is the only store. A friend or a team can also keep their spots in a folder, or share them on GitHub,
and you import them from there once.

To import spots from a folder, a `.spot` file or a GitHub repository, click Import… in the bar at the bottom of the
Store tab's list:

- Choose Folder or Spot File… to pick a folder of spots, one `.spot` folder or one `.spot` file. Openspot lists every
  `.spot` folder in a folder, at any depth.
- Choose GitHub Repository… to paste a link to a public repository, and optionally a folder in it, then click Import.
  Openspot fetches its spots once.

Either way, Openspot opens the page of the first spot, where Get is the review.

An import never installs a spot by itself. A folder and a GitHub repository aren't stores: Openspot never reads them
again, so a spot you import gets no update. To take a newer version, import it again.

To open one `.spot` file, you can also drag it onto the Hub window, or onto the panel.

You can also use the Import spot:

1. Search for Import and press Return.
2. Type a folder, or a link to a public GitHub repository, such as `github.com/celishq/openspot/tree/main/examples`.
   You can drag a folder into the field.
3. Press Find Spots (`⌘⏎`). Import opens the spots it finds in the Store.

- Openspot installs only a spot that someone signed.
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
`store get`, `store update`, `store revert` and `store open`. To import from a folder or GitHub, run
`openspot store open --file <folder or link>`.
