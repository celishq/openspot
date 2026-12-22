# Glossary

Each thing in Openspot has one name. The docs and the app use only these words, each with this one meaning.

## What you see

Each part sits inside the one above it:

```text
Openspot
├── panel: the search field, the cards under it and a hint
│   ├── attachment: beside the field, and Tab hands it to a spot
│   ├── card: one spot, which can open a sheet
│   │   └── sheet: pushes more sheets, and lists items
│   │       └── item: ⌘K opens its menu, and ⌘P a peek
│   └── Timeline: a sheet of what you copied and kept
├── menu bar, float: other places a spot can show
└── Hub: a window of Settings, your spots and the Store, beside the panel
```

| Word        | Means                                                                                       |
| ----------- | ------------------------------------------------------------------------------------------- |
| Openspot    | The app. It opens the panel when you press its shortcut, `⌃Space` by default.               |
| panel       | What the shortcut opens: the search field, the cards under it, and a hint.                 |
| spot        | One tool in Openspot, such as Ports or Clipboard. You install, arrange and remove spots.   |
| card        | A spot on the panel. A card has a size, from one cell to four by two.                       |
| hint        | The line under the panel that names the keys of what's selected, such as ⏎ Open.            |
| sheet       | What a card opens in the panel's place. A sheet can push more sheets, and `⌘[` goes back.   |
| item        | One entry of a list, such as a file, a port or a copy. You select, press and peek at items. |
| alias       | A short word of yours for a spot or an item. Type it in the search, and what it names comes first. |
| action      | Something a spot does, such as Copy or Stop. Return runs the first one, and `⌘K` lists all. |
| menu        | The list of actions that `⌘K` opens on a card, an item or an attachment.                    |
| attachment  | What you're working on, shown beside the search field, such as the files selected in Finder. Tab hands it to a spot. |
| alert       | What a program, such as a coding agent, asks or tells you on the Alerts card, until you answer or dismiss it. |
| channel     | A named place of yours that takes alerts from anywhere, such as from a server or a CI job, by its token. You add and remove channels in the Settings of Alerts, and each shows on the Mac that made it. |
| toast       | A short message under the menu bar, such as one that undoes a deletion. Click it to undo or fix what it says. |
| peek        | A quick look at the selected item, card or attachment, which `⌘P` opens.                    |
| Arrange     | The action that opens the Hub, where you choose which spots sit on the panel, and where.    |
| Hub         | The window of Settings, your spots and the Store, with the panel in a pane at its right.    |
| Spots       | The tab of the Hub that lists your spots.                                                   |
| Store       | The tab of the Hub that lists the spots you can install.                                    |
| Timeline    | What you copied and what your spots kept, newest first.                                     |
| Settings    | Every setting of Openspot and of each spot. The Settings tab of the Hub holds Openspot's own. |
| backup      | A copy of your settings, your spots and what they keep, which you can restore on another Mac. |
| permission  | What a spot is allowed to reach, such as the clipboard, the network or the screen. You give it once, to Openspot. |
| theme       | How Openspot looks: its colours, sizes, type, motion, picture, material and stickers, in one folder. A theme can give a spot, or one size of its card, a look of its own. |
| look        | What a theme gives the panel, a spot or one size of a card. You edit it in Appearance. |
| sticker     | A picture or a GIF that lies on the panel or on a card.                                     |
| library     | Every picture and sticker you added, kept for each theme you make.                          |
| setup       | Your panel and your spots, arranged for one part of your life, such as Work. You switch between setups, and share one as a `.setup` file. |
| menu bar, float | Other places a spot can show: in the menu bar, or in a small window at the pointer. |

## What a spot is made of

These words are for the developer pages. [The model](SPOTS.md#the-model) shows how they fit. Each one is also a key or a command, so it keeps this meaning exactly.

| Word        | Means                                                                                       |
| ----------- | ------------------------------------------------------------------------------------------- |
| `spot.toml` | The file that names a spot's program, title, icon, uses, actions and events.               |
| program     | The script or binary that Openspot runs, a `.js` file that runs inside the app, or a server that `main` names by its address. |
| word        | The argument Openspot runs the program with, such as `show` or `press`. Each action has one. |
| use         | A permission as a spot declares it, in `[uses]`, such as `clipboard`.                       |
| event       | News that a spot sends or hears, such as `openspot.panel.open`. No one answers it.          |
| binding     | Another spot that a spot may call or hear, named in `[bindings]`.                           |
| frame       | What the program prints for Openspot to draw: a list of blocks.                             |
| block       | One part of a frame, such as an `item`, a `button` or a `field`. Each starts with its kind. |
| class       | A word that sets how a block looks or where it shows, such as `card:hidden`.                |
| place       | Where a spot shows: `card`, `sheet`, `search`, `menubar`, `notification`, `peek` or `attachments`. |
| input, output | A typed value an action takes or gives back.                                              |
| taking action | An action with a `title` and one required input, such as Uninstall… on an app. It shows in the `⌘K` menu of each item, attachment or drop whose value its input takes. |
| pipe        | An input or an output of `type = "pipe"`: a stream of bytes, which the action reads with `openspot pipe in` and writes with `openspot pipe out`. |
| setting     | A value that people choose for a spot in Settings.                                          |
| view        | A SwiftUI file that draws a block of its own kind.                                          |
| live media  | A video that a spot's program pipes to `openspot media play <name>`, and that its view draws with `spot.media(name)`. |
| chop        | The picture an account signs with, in four layers: shape, body, relief and finish. It travels with each spot the account shares. |
| `.spot` file | One signed file that holds a spot, to share it.                                            |
| server      | A web address that Openspot reaches for a store, a handle registry or Alerts, such as `api.openspot.sh`. Settings › Developer names each one. |
| spot server | A server that runs spots, such as `https://example.com`. You add one with `openspot server add`, and `openspot spot browse` lists its spots. |
| authorize   | To send a request signed by your account, so its server knows it's you. A spot authorizes only to a site of its `[uses.network]` with `authorize = true`, and a read of a spot server only to one you added with Authorize as you. Not "sign in". |
| remote spot | A spot of yours that runs on a spot server: its `main` is the address of a spot the server runs, `<server>/spots/<id>`. Each remote spot has its own name, settings and card, and sends each word to the server. |
| store       | The relay store: the relay and the Blossom server that hold the releases people publish. The Store tab lists the approved ones, and it's the only source of updates. |
| import      | A one-time copy of spots from a GitHub link or a folder, which opens their review. Neither is a store, so an imported spot takes no update. |
| release     | One signed version of a spot. A release in the relay store carries the spot's proof and its `spot.toml`. |
| proposed release | A release in the relay store that no admin approved yet. Only an admin sees it.      |
| approval    | An admin's signed yes to a proposed release, after which the Store lists it.               |
