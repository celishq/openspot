# Glossary

Each thing in Openspot has one name. The docs and the app use only these words, each with this one meaning.

## What you see

Each part sits inside the one above it:

```text
Openspot
├── panel: the search field, the cards under it and a hint
│   ├── attachment: beside the field, and Tab hands it to a spot
│   └── card: one spot, which can open a sheet
│       └── sheet: pushes more sheets, and lists items
│           └── item: ⌘K opens its menu, and ⌘P a peek
├── Timeline: a window of what you copied and kept
├── menu bar, desktop, float: other places a spot can show
└── Hub: a window of Settings, your spots and the Store, beside the panel
```

| Word        | Means                                                                                       |
| ----------- | ------------------------------------------------------------------------------------------- |
| panel       | What the shortcut opens: the search field, the cards under it, and a hint.                 |
| spot        | One tool in Openspot, such as Ports or Clipboard. You install, arrange and remove spots.   |
| card        | A spot on the panel or the desktop. A card has a size, from one cell to four by two.                       |
| float       | A spot in a window of its own. Its `⌘K` menu, a shortcut or a shake opens it.               |
| hint        | The line under the panel that names the keys of what's selected, such as ⏎ Open.            |
| sheet       | What a card opens in the panel's place. A sheet can push more sheets, and `⌘[` goes back.   |
| item        | One entry of a list, such as a file, a port or a copy. You select, press and peek at items. |
| alias       | A short word of yours for a spot or an item. Type it in the search, and what it names comes first. |
| gap         | A name in braces in a link or a snippet, such as `{query}`. Each use fills it with what you type, or with the date or the clipboard. |
| slash command | A word after `/` that starts a spot with what you type, such as `/translate`.          |
| action      | Something a spot does, such as Copy or Stop. Return runs the first one, and `⌘K` lists all. |
| menu        | The list of actions that `⌘K` opens on a card, an item or an attachment.                    |
| attachment  | What you're working on, shown beside the search field, such as the files selected in Finder. Tab hands it to a spot. |
| alert       | What a program, such as a coding agent, asks or tells you on the Alerts card, until you answer or dismiss it. |
| channel     | A private address of yours. What a script, a server or a phone sends there comes to the spots you choose. |
| toast       | A short message under the menu bar, such as one that undoes a deletion. Click it to undo or fix what it says. The place `notification` and the `notify` command show one. |
| peek        | A quick look at the selected item, card or attachment, or at the text you type, which `⌘P` opens.                    |
| Arrange     | The action that opens the Hub, where you choose which spots sit on the panel, and where.    |
| Hub         | The window of Settings, your spots and the Store, with the panel in a pane at its right.    |
| Spots       | The tab of the Hub that lists your spots.                                                   |
| Store       | The tab of the Hub that lists the spots you can install.                                    |
| Timeline    | The window of what you copied and what your spots kept, newest first.                       |
| session     | One stretch of what you did in the panel. `⇧⌘[` goes back to the one before.               |
| Settings    | Every setting of Openspot and of each spot. The Settings tab of the Hub holds Openspot's own. |
| backup      | A copy of your settings, your spots and what they keep, which you can restore on another Mac. |
| permission  | What a spot is allowed to reach, such as the clipboard, the network or the screen. You give it once, to Openspot. |
| level       | What a spot can do with your data, in one line, such as Stays on Your Mac. The Store and the review show it first. |
| account     | What signs the spots you share. It comes from 12 words, with no email and no password.      |
| handle      | The name of an account, such as `alice@openspot.sh`.                                        |
| chop        | The picture an account signs with. It travels with each spot the account shares.           |
| theme       | The colours, glass, sizes, type and motion of Openspot.                                     |
| setup       | Your panel and your spots, arranged for one part of your life, such as Work. |

## What a spot is made of

These words are for the developer pages. [The model](SPOTS.md#the-model) shows how they fit. Each one is also a key or a command, so it keeps this meaning exactly.

| Word        | Means                                                                                       |
| ----------- | ------------------------------------------------------------------------------------------- |
| `spot.toml` | The file that names a spot's program, title, icon, uses, actions and events.               |
| program     | The script or binary that Openspot runs, a `.js` file that runs inside the app, or a server that `main` names by its address. |
| word        | The argument Openspot runs the program with, such as `show` or `press`. Each action has one. |
| use         | A permission as a spot declares it, in `[uses]`, such as `calendar`.                        |
| event       | News that a spot sends or hears, such as `openspot.panel.open`. No one answers it.          |
| binding     | Another spot that a spot may call or hear, named in `[bindings]`.                           |
| frame       | What the program prints for Openspot to draw: a list of blocks.                             |
| block       | One part of a frame, such as an `item`, a `button` or a `field`. Each starts with its kind. |
| class       | A word that sets how a block looks or where it shows, such as `card:hidden`.                |
| place       | Where a spot shows: `card`, `sheet`, `search`, `menubar`, `notification`, `peek` or `attachments`. |
| input, output | A typed value an action takes or gives back.                                              |
| pipe        | An input or an output of `type = "pipe"`: a stream of bytes, which the action reads with `openspot pipe in` and writes with `openspot pipe out`. |
| setting     | A value that people choose for a spot in Settings.                                          |
| view        | A SwiftUI file that draws a block of its own kind.                                          |
| `.spot` file | One signed file that holds a spot, to share it.                                            |
| server      | A web address that Openspot reaches for a store, a handle registry or your channels, such as `api.openspot.sh`. Settings › Servers names each one. A spot server is one that runs spots, such as `https://example.com`. |
| member      | A person whom a spot server knows, by the one name that its `server.toml` gives them.       |
| role        | What some members of a spot server can run: spots, or single actions.                       |
| job         | Work of a spot on a server that outlives its call: it can wait for days, and goes on after a restart. |
| approval    | A yes that a job waits for, from a member other than the one who asked.                     |
| authorize   | To send a request signed by your account, so its server knows it's you. A spot authorizes only to a site of its `[uses.network]` with `authorize = true`, and a read of a spot server only to one you added with Authorize as you. Not "sign in". |
| remote spot | A spot of yours that runs on a spot server: its `main` is the address of a spot the server runs, `<server>/spots/<id>`. Each remote spot has its own name, settings and card, and sends each word to the server. |
| store       | A relay and a Blossom server that hold the releases people publish. Openspot's own, the relay store, is the default, and you add others in Settings › Servers. The Store tab lists their spots, and only a store brings updates. |
| import      | A one-time copy of spots from a GitHub link or a folder, which opens their review. Neither is a store, so an imported spot takes no update. |
| release     | One signed version of a spot. A release in the relay store carries the spot's proof and its `spot.toml`. |
| proposal    | A release that waits for an admin of the store. Only an admin and its author see it.       |
| verdict     | An admin's signed answer to a proposal: approved or rejected, a rejection with its reason. |
| author      | An account that the owner of a spot names in `[authors]`, so its releases update the spot. |
