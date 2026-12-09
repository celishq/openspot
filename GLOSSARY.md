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
│   ├── Timeline: a sheet of what you copied and kept
│   └── Arrange: the mode in which you place the cards
├── menu bar, window, float: other places a spot can show
└── Store, Settings: windows of their own
```

| Word        | Means                                                                                       |
| ----------- | ------------------------------------------------------------------------------------------- |
| Openspot    | The app. It opens the panel when you press its shortcut, `⌃Space` by default.               |
| panel       | What the shortcut opens: the search field, the cards under it, and a hint.                 |
| spot        | One tool in Openspot, such as Ports or Clipboard. You install, arrange and remove spots.   |
| card        | A spot on the panel. A card has a size, from one cell to four by two.                       |
| sheet       | What a card opens in the panel's place. A sheet can push more sheets, and `⌘[` goes back.   |
| item        | One entry of a list, such as a file, a port or a copy. You select, press and peek at items. |
| action      | Something a spot does, such as Copy or Stop. Return runs the first one, and `⌘K` lists all. |
| menu        | The list of actions that `⌘K` opens on a card, an item or an attachment.                    |
| attachment  | What you're working on, shown beside the search field, such as the files selected in Finder. Tab hands it to a spot. |
| toast       | A short note under the menu bar, such as one that undoes a deletion. Click it to undo or fix what it says. |
| peek        | A quick look at the selected item, card or attachment, which `⌘P` opens.                    |
| Arrange     | The mode in which you choose which spots sit on the panel, and where.                       |
| Store       | The window that shows the spots you have and installs new ones.                             |
| Timeline    | What you copied and what your spots kept, newest first.                                     |
| Settings    | The window with every setting of Openspot and of each spot.                                 |
| permission  | What a spot is allowed to reach, such as the clipboard, the network or the screen. You give it once, to Openspot. |
| theme       | The colours, glass, sizes, type and motion of Openspot.                                     |
| menu bar, window, float | Other places a spot can show: in the menu bar, in a window of its own, or in a small window at the pointer. |

## What a spot is made of

These words are for the developer pages. [The model](SPOTS.md#the-model) shows how they fit. Each one is also a key or a command, so it keeps this meaning exactly.

| Word        | Means                                                                                       |
| ----------- | ------------------------------------------------------------------------------------------- |
| `spot.toml` | The file that names a spot's program, title, icon, uses, actions and events.               |
| program     | The script or binary that Openspot runs, or a `.js` file that runs inside the app.         |
| word        | The argument Openspot runs the program with, such as `show` or `press`. Each action has one. |
| use         | A permission as a spot declares it, in `[uses]`, such as `clipboard`.                       |
| event       | News that a spot sends or hears, such as `openspot.power.change`. It runs a word of its own name, and no one answers it. |
| binding     | Another spot that a spot may call or hear, named in `[bindings]`.                           |
| run         | One start of a spot's program for a word, until it exits, with each program it starts. One run can answer many calls. |
| process     | One program that runs on the system: a spot's program, or one that it starts. A run holds its processes, and they end with it. |
| call        | One word sent to a spot's program, and its answer, until its end. The first word of a run is call 0. |
| read        | A call that asks what to show, such as `show` or `search`. It changes nothing, and Openspot stops one that nobody wants. |
| act         | A call that may change the Mac, such as a press, or the word that an event runs. It keeps running when nobody waits for it. |
| token       | The secret that names one call and carries its rights. It ends when its call ends.           |
| link        | What an `openspot` command carries to Openspot: the token of a call, from a process of a spot's run. |
| server      | The one process of a spot that takes its later calls and events, through `openspot calls`.   |
| frame       | What the program prints for Openspot to draw: a list of blocks.                             |
| block       | One part of a frame, such as an `item`, a `button` or a `field`. Each starts with its kind. |
| class       | A word that sets how a block looks or where it shows, such as `card:hidden`.                |
| place       | Where a spot shows: `card`, `sheet`, `search`, `menubar`, `notification`, `peek` or `attachments`. |
| input, output | A typed value an action takes or gives back.                                              |
| setting     | A value that people choose for a spot in Settings.                                          |
| view        | A SwiftUI file that draws a block of its own kind.                                          |
| `.spot` file | One signed file that holds a spot, to share it.                                            |
