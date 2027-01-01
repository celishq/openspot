# openspot — repo conventions

## Layout

- `app/` is the Mac app, built with XcodeGen from `app/project.yml`. Run `xcodegen generate` in `app/` after you
  add or move a file. Targets:
  - `Core/` — the spot contract and loading. It imports no UI framework; see [Core and Shell](#core-and-shell).
    `Core/Store/` is what the Store offers, with the file server it talks to in `Network/`, the releases that an admin judges in `Proposals/`, the state of a person's own in `OwnReleases/`, and the signed labels that both read in `Labels/`. `Core/MySpots/` is what a person has, and how a spot is reviewed
    and lands there. `Core/Sharing/` packs, signs and publishes a spot. `Core/Setups/` is the arrangements a person switches between, each a `Setup`, and its `Share/` the file that carries one to another Mac. `Core/App/Settings/` is every setting as a `SettingRow`: `App/` holds the settings of Openspot and their pages, `Spot/` those of a spot and its page, `SpotSettings`, `Book/` what the open window shows, and `Call/` the `openspot setting` command. `Core/Account/` is who signs, and its `Chop/` the picture an account signs with. `Core/Nostr/` is the message protocol that the Store and the channels share: signed events, the connection to a relay, and in `Gift/` a text that only its reader opens. `Core/Channels/` is the private addresses that take messages, and each message that is still open with its answer. `Core/Shortcuts/` is each shortcut, who has it and the keyboard that shows it. `Core/Trust/` is what a spot may read and where it may send: its `Level/` with the rows that show it, the `Sites/` it reaches, its `Sandbox/`, and what a view may call. `Core/Places/` is where a spot shows, each a `SpotPlace`: the `Panel/`, the `Desktop/`, a `Float/` and the `MenuBar/`. Its `Panel/Layout/` is where each card of the panel lies: `CardPlaces` holds the place a card owns, which Arrange shows and a save keeps, and the place it shows at while a card prints more rows or none, and `OpenRows` holds how many rows are open and their free cells. Its `Panel/Form/` is a form: its fields and choices, its keys, and in `FormSession` where it goes back to. Its `Panel/Reorder/` is how a row is dragged or stepped to a new place, in a list and in the `⌘K` menu, and `Shell/Reorder/` draws it. Its `Panel/Window/` is the window of the panel: its frame, its place on the screen, and in `PanelHeight` its height and when it scrolls. Its `Panel/Press/` is a press: whether it closes the panel, and what it says while it runs. `Core/Runtime/Run/Press/` is how a run takes one. `Core/TextFile/` is the text of a file that a field edits: its load, its save and what another app changes in it. `Core/Places/Toast/` is the notifications under the menu bar, which show with the panel closed too, and its `Sound/` the sound of one: which one plays, for how long, and who chose it. `Core/Hub/` is the Hub window: its `Tabs/`, the `Rows/` of its list with what is selected, its `Search/`, the `History/` of its pages, the `Details/` of a page and the `Pane/` that holds the panel. `Core/Mac/Clipboard/Loan/` is the clipboard that a paste or a secret borrows and gives back. `Core/Pictures/` is the pictures that come from the web.
  - `Shell/` — the menu bar app, the panel and the hotkey. Imports AppKit and SwiftUI. Its `Places/` draws each place of `Core/Places/`, by the same names. Its `OlderMac/` holds each view and modifier that falls back to a plainer one on macOS 15, and `Surface/Glass/` the system glass and its frosted stand-in.
  - `Client/` — the `openspot` command, which talks to the running app.
  - `Shared/` — the files that both `Client/` and `Core/` compile: how the command finds the app's socket, hands it its stdin, stdout and stderr, and finds its run's link.
  - `QuickLook/` — the Quick Look extension, which shows a `.spot` file or folder in Finder. It runs in the App Sandbox, so it
    reads no state of the person and starts no process. It compiles the views of `Shell/` that its page needs, listed in
    `app/project.yml`. It leaves out `SpotViews` and has a stand-in for `NodeSpotView`, so it never loads a spot's own view.
  - `StandIn/` — a small program for tests: a capability that needs no Mac feature. It does not ship.
  - `Views/` — `openspot-views`, which a Release build runs to compile each view of the core spots into a
    `.view`, beside its source, so that it draws on a Mac with no developer tools. It does not ship. Debug compiles each at
    its first use. The build runs the `build` of each spot of `core/`, `store/` and `examples/` that is due
    (`scripts/spot-build.sh`), and a Release build signs each program.
  - `Tests/` — XCTest, through `@testable import OpenspotCore`.
- The Debug build is `Openspot Nightly.app`, with the program `OpenspotNightly` and the bundle id `openspot.celis.ai.dev`. The Preview
  configuration, which `make preview` builds, is the same app, optimized as Release is. Release keeps
  `Openspot`. The `openspot` command runs the program that `CFBundleExecutable` of its bundle names. [Change the app](CONTRIBUTING.md#change-the-app)
  says where it is built.
- `app/Keywords/` holds the CLDR keywords of emoji and symbols, one xz file per language. `scripts/emoji-keywords.py` writes
  it from a pinned CLDR version, and the build copies it into the app.
- `app/Logos/` holds the logos of services, one `<name>.png` each, which `icon=logo:<name>` shows. `Logo+All.swift` gives each
  its tile colour and its sites, and [Logos](docs/reference/logos.md) lists them. `make logos` writes that list, draws the PNGs at one visual size from
  the art in `app/Icon/logos/`, where art in `full/` fills its whole tile, then pictures them all on light and on dark in `.temp/logo-sheet`. Take new art from the brand's own site, since a library can hold an old logo.
- `app/Themes/` holds the built-in themes, each in `<name>.theme/theme.toml`. Openspot, in `openspot.theme`, sets every choice,
  and each other built-in theme sets only the choices it changes. The build copies them into the app.
  [The keys of a theme](docs/reference/theme-keys.md) lists its keys, and [Change the look of Openspot](docs/use/themes.md) says how a person
  changes it.
- `app/Core/Agents/` is what a coding agent gets: each `Agent` that Openspot knows, the `Prompt/` it follows, the note in the spots folder, and in `Access/` what Settings › Agents & Terminal turns on, a skill that names the app that wrote it and the spots folder in Codex's sandbox. `SpotChecks` checks a spot after each change of its files, into `checks/` beside the spots folder, for an agent whose sandbox starts no spot.
- `app/Frames/` holds the example frames that the Playground opens, one `<name>.frame` each. The build copies it into the app.
- `core/` holds the source of the core spots, each a `<name>.spot` folder. The build copies it into the app, and they run
  from there. `core/openspot.spot/` holds the spots of the app itself, such as Settings, which are always on and use only the `openspot`
  API. No code outside that folder names one of them. They run only from the app, so a change to one needs a build. [core/AGENTS.md](core/AGENTS.md) holds the rules of a spot and of an
  example.
- `store/` holds the source of the spots that the project publishes to the relay store, and a test checks them. The app
  doesn't ship them, since the relay is its only store. `make spots` lists the spots of `store/`, `examples/` and `admin/` by their ids. `make spots-install S=<id>` copies one into the spots of a Debug build, and with no id it copies every store spot. It first draws the pictures of the looks of To-Do List again (`store/to-do-list.spot/tests/pictures.sh`) when their code has changed. `make store-publish TO=local|production` publishes each of them; [Change the app](CONTRIBUTING.md#change-the-app) says how. `make store-status` says what is left to do for each in production, and `S="rss wishes"` limits it, `store-sign` and `store-publish` to a list. `make store-sign TO=production` signs each of them in place with `openspot spot publish`, as the account of the installed app, so run it with the project's account. `make store-publish TO=production` stops when the source of one isn't as it was signed. A spot whose source is unchanged keeps its version and its signed program, whatever toolchain built it since. `make store-sign TO=local` signs them as the test account of a Debug build into `.temp/store-sign` and verifies each, so a test never changes `store/`. A core spot is part of the app, which signs it, so it holds no `.openspot`, and its page names Openspot as its author.
  `make samples` writes the samples of each spot of `store/` and `admin/` that has a recipe, such as `store/words.spot/tests/samples.sh`, from what the spot prints
  for each made-up state, and `SpotSamplesTests` fails when they differ. The recipe of a signed spot stays in
  `scripts/samples/` until its next version, since a move changes what was signed.
  [Checks](core/AGENTS.md#checks) says where the tests of a store spot are. `make store-sign` runs those of each spot it is about to sign,
  and signs nothing when one fails. `make verify` and a release skip them.
- `examples/` holds spots that show a feature, such as a view. The app does not ship them, and a test checks them.
  `make examples` copies them into the spots of a Debug build.
- `admin/` holds the spots of an admin of the Store, such as Review Queue, which counts the proposed releases and approves or
  rejects each. The app does not ship them, and a test checks them. `make admin` copies them into the spots of a Debug build.
- `server/` is the spot server, the npm package `openspot-server`: a Worker that runs the spots of a team. It has its own checks, `make server`, and its own version, and takes nothing from the rest of the repo, so it can leave it. [Its README](server/README.md) says what each folder holds. `make verify` only compares the files that it copies from the app.
- `plans/` holds design plans. It is git-ignored.
- `.temp/` holds throwaway mock-ups and screenshots. It is git-ignored.
- `.temp/openspot/` holds the spots and the config of a Debug build, so that it never changes `core/` or
  `~/.config/openspot`. The core spots run from the app, as on a new Mac, so a change to one in `core/` shows after a build. `make dev-state` quits the Debug app and empties it, so its next run opens the Welcome. `make account AS=none` removes the account of a Debug build, its only copy, so the next share asks for a key; the running app sees it at once. `make demo D=attachment` adds the four attachment sources, six demo sources and a spot that shows what it is handed, so Tab in the Debug panel has chips to turn. `make demo D=toast` builds the Debug app and sends it a few toasts. `make account AS=alice` signs the Debug build in as one of three test accounts, `alice`, `bob` or `carol`, each with its own handle and chop; with no `AS` it says who is signed in. A Debug build asks the local handle registry at `localhost:8789` over http, and never `openspot.sh`; `OPENSPOT_REGISTRIES=<domains>`, or Settings › Servers › Handle registries, lists others. `make demo D=signing` writes a signed `.spot` file for each state of a release into `.temp/signing-demo/`, for a double-click in the Debug app; `SigningDemoTests` checks what `openspot spot verify` says of each.

## Writing

- Say each thing once, in one place, and link to it from other places. Use the fewest words that keep the meaning. Short
  sentences, never fragments.
- A name is a noun for what a thing is. No `-er`/`-or` suffix (`Manager`, `Handler`, `Renderer`). `scripts/check-names.sh`
  fails on a type with such a suffix.
- One primary type per file. The filename matches it. A file of extensions is named `Type+Topic.swift`.
  `scripts/check-files.sh` fails on a file that breaks this.
- Nouns own their data. Verbs are methods on the noun that owns the data.
- A toast or a failure line follows [Write a message](docs/reference/commands-show.md#write-a-message).
- Text that a person reads in the app, and every doc, follows the [Apple Style Guide](https://help.apple.com/applestyleguide/):
  Return, not Enter, keys as symbols, such as `⌘K`, and "your" for what is the person's. A doc speaks to "you", in verbs
  and everyday words, with contractions, and gives a task as "To …, do …". The words a spot's contract defines, such as
  use, word, frame and block, keep that meaning, and the person's pages in `docs/use` don't need them. A spot's `detail` follows [its rule](core/AGENTS.md#rules).

### The parts of the panel

Each part of what the key opens has one name, in words and in code.

- The **panel** is what the key opens: the field, the cards under it and the hint. Its cards lie on a layout of cells
  (`PanelLayout`, `PanelCell`), and a spot is on the panel or off it (`isOnPanel`). A word that people or spots use, such
  as `openspot panel`, the `openspot.panel.open` event, `panel-key` and Esc that closes the panel, says panel too. So does a name of
  its showing and hiding, such as `panelWillShow` and `isPanelOpen`.
- The **window** is the whole floating surface that holds the panel, a sheet or the menu, by its shape and mode:
  `WindowFoot`, `WindowMode`, `SpotTokens.sevenRowFrame`. An AppKit panel type, such as `SpotsPanel` or `ToastPanel`, keeps
  AppKit's word.
- A **card** is one spot on the panel. A **sheet** is the page a card or the field opens. The **menu** is the ⌘K menu of
  a card, a row or a chip.
- **grid** names only a layout of equal columns: the `grid grid-cols-<n>` class, SwiftUI `Grid` and the item grid of a
  sheet (`SpotItemGrid`).

## Docs

`GLOSSARY.md` gives each word of the product its one meaning, and every doc and text of the app uses only its words. `SPOTS.md` is the map of a spot's contract: `docs/first-spot.md` builds the first spot, a page in `docs/show`, `docs/act`, `docs/remember`, `docs/react`, `docs/connect` and `docs/further` for each goal, `docs/server` for who runs a spot server, and `docs/reference` the protocol and every key, block, class and command, with a page for each `openspot` noun that has a guide. The build joins these pages into the guide of the app, which `openspot guide` and `openspot help <noun>` print, so the app's help is the docs. `MANUAL.md` is the map of the person's pages, one task each in `docs/use`, `TRUST.md` what Openspot shows the person about a spot, and `core/AGENTS.md` the words of the app's own spots. No doc describes the app's code.

A page that starts with the frontmatter `draft: true` stays off the website and out of the guide, so no map and no other page links to it. To publish it, remove those lines and add its links.

`make verify` checks facts, not style: a link or a cited heading that doesn't exist (`DocReferenceTests`), an `sh`, `js` or `swift` example that doesn't run (`DocExampleTests`; mark one that needs a network or a rare tool `norun` after its language, such as `js norun`, and use `text` only for what is no code, such as a tree or a diagram), a picture of a page older than its example (`GuideImageTests`), an `openspot` command that a doc names but the command doesn't take (`DocCommandTests`), and a table of the reference that says otherwise than the code (`CommandFactsTests` and each `…TableTests`).

## Comments

- Code and the scripts in `scripts/` hold no comment and no docstring. A spot may; see [core/AGENTS.md](core/AGENTS.md). A name, a type or a test says what a comment would.
- The one exception is a `// @todo #<id>` puzzle.
- `make verify` runs `scripts/check-comments.sh`, which fails on a comment.

## UX

Each spot follows [Use the keys of a spot](docs/use/keys.md): Return does its main action, `⌘,` opens
its Settings, `⌘` Return presses the main button where one shows or pastes a value, `⌘Y` its History, `⌘K` the menu of all actions. Openspot makes these for every spot, so a rule changes in one place.

- Settings follow the level they change. openspot's Settings hold only the app's rows. A spot's page asks a person's
  questions in their order: its on/off switch by its title, what blocks it with Allow…, its own Settings, Where It Shows, Search, Shortcuts, then
  Permissions and About. Every key row has the same Not set and `⌘⌫` Remove. A key row shows only where a press does something.
- A page of settings follows these principles, the first one first:
  1. Split by object first and by task inside, ordered by how often it's used. Group by function only for an overview, such as
     Keyboard, which may repeat a setting that lives elsewhere when both change the same value.
  2. Show the result, not only the switch: a row that the pane can preview shows it there while the pointer is on it.
  3. One page answers one question, which its name says.
  4. What decides comes first, then what blocks, then everyday choices, then rare ones.
  5. A name says what happens for the person, not which part of the app it is.
  6. Each thing is set, shown and explained in one place.
  7. Rows that a person decides together sit together under a title.
  8. A problem and a risk are in sight, and every other explanation is behind an ⓘ.
  9. Use the Mac's own form, unless ours shows something it can't.
- A card's ⌘K menu goes from use, to change, to other spots, to away (`MenuSection`). `core/openspot.spot/spot.toml` gives the standard actions their section, and a rare one is found only by typing. An act on no card, such as Arrange, is a spot that search finds, not a row.
  `⌘K`, a right click and a force click open the menu of a card or a row, even when it holds only the rows the footer shows.
- Making and changing a spot both go through one form: describe it, pick an agent, then Build (`⌘⏎`) or Copy prompt
  (`⇧⌘⏎`). With no agent on the Mac, only Copy prompt (`⌘⏎`) shows. The prompt tells the agent to finish alone, with no question.

## Core and Shell

- `Core/` imports only Foundation, Compression, CoreGraphics, CryptoKit, CommonCrypto, ImageIO, JavaScriptCore, Network, Observation, os, P256K, Security
  and Synchronization. `make verify` runs `scripts/check-core.sh`, which fails on any other import, also after an attribute
  such as `@preconcurrency`.
- Logic that a window needs goes in `Core/`. Only drawing and window handling go in `Shell/`.
- Each size, colour, strength, font and motion value has one name in a token file: `SpotTokens` (measured base values in
  `Core/Theme/SpotTokens.swift`, formulas over them in `Core/Theme/SpotTokens+Derived.swift`, sizes of single parts in
  `Core/Theme/SpotTokens+Parts.swift`), `SpotTheme`, `SpotType` and `MotionTokens`. A theme file names only the choices of a theme, so a
  new theme is one more file. `Core/Theme/` works out every other value from them by rules anchored on the measured values
  of Openspot, and `SpotTheme`, `SpotType`, `SpotTokens` and `MotionTokens` read the result. A colour of the theme is a `SpotColor`,
  a style that picks its value from the colour scheme without AppKit; take its `.color` only where an API needs a `Color`. The defaults of the rules
  mirror the choices in `app/Themes/openspot.theme/theme.toml`, which `ThemeTests` checks. A value that no theme chooses,
  such as a colour of one card, is a constant in a token file. `make verify` runs `scripts/check-tokens.sh`, which fails
  on a number or a colour written for the look in `Shell/`, outside the token files, `Shell/Picture`, `Shell/Mac` and
  `Shell/Tools`.
- Glass is system glass, drawn by `spotGlass`, which wraps `glassEffect`. macOS 15 has none, so there `SpotFrost` draws a system material with the same tint and a rim. `OPENSPOT_GLASS=frost` shows it in a Debug build on a newer Mac. Each shape draws its own glass, outside a
  `GlassEffectContainer` (except the bars of `HubFootBar`), since a container drops each opacity and scale after `glassEffect`, and the panel hides an open card and
  hides itself by opacity. The panel's scroll edge is one gradient mask over the scroll view, so it cuts each card and
  its marks row by row. A fade dims the content before `glassEffect` (`spotFade`) and
  keeps the glass whole until its last third (`SpotTheme.glassStrength`), so faded glass never shows a sharp page.
  `make verify` runs `scripts/check-glass.sh`, which fails on `NSVisualEffectView` or a private Core Animation name in
  `Shell/`, outside `Shell/Surface/SpotBackdropBlur.swift`.
- Each app window is an `AppWindow`, so it has the same title bar, keys and Dock presence, and
  the system material, not glass, so the glass of what it shows stands out. A window whose SwiftUI content brings a toolbar has an empty one before its content, so the toolbar's arrival does not grow
  the window and lay out its whole content again. Settings ends at its content, as System Settings does. `make verify` runs `scripts/check-windows.sh`, which fails on a window
  that `Shell/` makes elsewhere, except the panel and its parts, the screen backdrop under it, the screen guides of its drag, the toast, a float with no title bar, the `⌘K` menu of a float, a card on the desktop, the app to drag into System Settings, the screen pick and an off-screen picture. The Hub is a `HubWindow`, which owns the rules only the Hub has, such as its keys and opening with no field focused.
- A surface has one shape, a `SurfaceEdge` of Core drawn by `SpotRoundShape`, and its glass, its clip, its ring and its
  other marks take that value. A part inside it takes `inner()` of the edge it reads from `spotSurfaceEdge`. A titled
  window follows the corner that macOS gives it. A borderless window gives its
  content view the edge of its surface (`NSWindow.take`). `make verify` runs `scripts/check-shapes.sh`, which fails on a
  `RoundedRectangle` in `Shell/` outside `Shell/Surface/SpotRoundShape.swift`.
- The soft backdrop of the panel is one fade around the content, `BackdropFade` in Core: none at the outer edge of the
  halo, full at the content, and the blur full under it by `halo-inset`, so text fades out at the edge of the tiles. It shows as the system's variable blur (`SpotBackdropBlur`) or as a tint
  (`SpotBackdropTint`), both masked by the same small picture of the fade (`SpotBackdropFade`), drawn again only when
  the backdrop's resting shape changes. While its area moves, each frame's picture is cut from slices of one drawn picture (`BackdropFade.slices`), and drawn afresh only when the area has no straight band. The backdrop hides by opacity alone. The Hub's pane shows the panel on the system's inspector background, with no backdrop. A blur that covers the screen
  samples it at `SpotTokens.backdropCoverScale`, since the system blurs it again in each frame in which anything under it changes.
- The Hub's list is the system's sidebar list in each tab, one `HubRow` for each item: the icon, the name and a short description. It draws no card of a spot, since the pane shows the
  panel and a spot's page shows its card. A page of Settings shows a plain symbol and a grey selection (`HubPlainSymbol`, `HubQuietSelection`); a spot keeps its coloured icon and the system's accent selection. A view that loads what it shows takes `spotLoad` in place of `task`, so a kept picture of it (`KeptIcon`) waits for the load.
- Only a card on the panel, on its copy in the Hub's pane or carried over either is glass. Every other card, such as the stage of
  a spot's page, is flat: its stage sets `spotMaterial` to flat.
- A picture drawn off screen cannot hold system glass. It goes through `SpotPicture`, which turns the glass off, and the
  glass check fails on a file of `Shell/Picture` that draws one another way.

## Performance

A frame has 8.3 ms at 120 Hz. Each interaction (a press, a key, an arrow, a drag, a motion) uses no more than 4 ms of the main
thread in each frame. At idle, the app wakes only for work that is due, and holds only the memory a warm panel needs. Each rule
below is one a reviewer can check in a diff.

### The press

- A press reads no disk, starts no process and asks the window server nothing. Read ahead in the background, and check only a
  cheap stamp at the press.
- The main thread never waits on a spot. The one exception: the answers to a key share one wait of 2 ms at most.
- A press makes one update. The animated change goes first in it, or alone, since SwiftUI animates a view by the first change
  it sees in an update.
- SwiftUI applies the pending update at once when a write comes in a transaction of another kind, and a transaction with a
  completion is of a kind of its own. So a cut (`snap`) carries no completion, and the hint of a press that made a change is
  written in that change's own transaction (`SpotsHost.join`), since only the same transaction value joins it, so the press stays
  one update. The hint then crossfades on the press's motion.
- Each entry point of a person's act runs in `asOnePress`. A source of the hint only marks it stale. The outermost press works the
  hint out once and writes it as its last change, so no setter writes the hint, and the observation's hop works it out only for a
  change that no press made. A setter must not write through `change`, since `withTransaction` can flush the pending update, and
  a body can then run between two writes that it reads together, such as `visible` and `placements`. `make verify` runs `scripts/check-presses.sh`, which fails on a `change(` inside a setter in `Core/` or in a function of the same file that the setter calls, and on a
  public `SpotsModel` method that a gesture, a button, a key or a drop closure of `Shell/` calls and that, after its guards, neither
  starts with `asOnePress` nor only calls a method that does, except the fast signals of `scripts/fast-signals.txt` (`dragSpot`,
  `resizeSpot`, `panelScrolled` and `setLevel`), which fire on each move of a drag, a slider or a scroll and so are no press.

### Where work lives

- A getter, a computed property and a static factory read only memory. They touch no disk, start no process and change no
  state. Work that reads the disk is a method named for it, such as `read()` or `scan()`. `scripts/check-getters.sh` fails on
  a getter or a static factory that reads the disk, also by `fopen`, `fread` or `readPlist`.
- The model and the views do not read the disk. A loader, such as `KeptScan` or `ConfigFile`, reads it at a load, and the
  rest read the value it kept.
- Code starts a process only through `ScriptProcess`, which gives it a limit, a stop and the end of its group.
  `scripts/check-processes.sh` fails on another `Process()`.
- The main thread never waits for another app to launch. `Shell/` opens a file, an app or a link with
  `NSWorkspace.opens(_:)`, which it awaits. `scripts/check-opens.sh` fails on the `open` of `NSWorkspace` that blocks.
- A stamp holds only what changes the result it guards. A choice that filters the result, such as which spots are on, is
  applied after the kept result, not put in the stamp.

### What a view reads

- A view reads only the state it shows. Move each read of a value that changes fast into the smallest child or modifier that
  shows it, behind an `if` on the fact that does not change.
- A fast signal, such as a held key, a drag or a slider, lives in its own value or in local `@State`, and reaches the model
  at its end or after a pause.
- Write an observed value only when it changes. A mutating call on an observed collection tells every reader, so guard it too.
  Mark a field that no view reads `@ObservationIgnored`.
- Store a derived value that views read, and write it where its source changes. A computed property over a list reruns on
  each read.
- A child view takes plain values, not closures, so its container skips it when nothing changed.
- A fact that only a few leaf views need is read by the leaf from the model, never written into the environment of a container.
  A card reads a panel-wide fact, such as the open sheet, only when it is the selected card (`focus(ofCard:)`).
- Attach a preference only where it can hold a value. A panel card carries no `SpotMenuAnchor`, since the menu takes its card from
  `SpotsModel.menuCard`; a sheet row that can mark the menu keeps its selected-or-not switch in a leaf (`MenuMark`).
- A body does no pass over a list, no parse, no `stat`, no formatter or regex made anew, and no picture drawn. Do that work
  once, where the data arrives.

### Lists and search

- Fold and index each item's text once, when the list loads. A key folds only the query.
- Build each thing made from the query once per query, and pass it on.
- A list that can be long is lazy, or builds only the cells near the visible band. In a grid that is not lazy, a cell is a
  plain view with a tap and the button trait, not a `Button`.
- One drop target and one pointer area on a container that holds still, not one per moving item. The panel takes no
  pointer while a sheet grows or shrinks, since SwiftUI tests a still pointer against the panel on each frame in which
  content moves under it.

### Motion

Each motion is one of six kinds, each with one curve in `Shell/Surface/SpotMotion.swift`: grow (and its way back), move,
fade, press, zoom, and the scale of the Hub's canvas. The Hub is a window of its own, and the panel never moves into it. Each duration, bounce and motion scale is in `Core/Theme/MotionTokens.swift`. A part of a surface that grows
takes its look from the surface's progress, by `SheetMorph`, and keeps no curve of its own. `Core/Places/Panel/Motion/` holds the geometry and the clock of each motion, such as `SheetMorph`, `SheetPush` and `SheetOpening`. `make verify` runs
`scripts/check-motion.sh`, which fails on a curve written anywhere else in `app/` or `scripts/`, except the base that `SpotSpring` builds for each spring of `SpotMotion`.

- A motion takes its kind from `SpotMotion` and each value from `MotionTokens`. A transition only fades, on the motion of
  its change, and adds no offset, scale or curve of its own. When no kind or token fits, propose a new one to the person
  before you add it.

- Move a view with FLIP: lay it out at its last place, then animate only `offset`, `scaleEffect` and `opacity` from its
  first place. Do not animate a frame, a padding, a font, a text width or a blur radius.
- Each block of a spot's tree is a geometry group (`NodeFace`), so what it holds moves with it. Without one, SwiftUI moves each word and
  each fill from its old place in the window to its new one on its own, and a number leaves its tile while a card changes size.
- Grow a surface with an animated shape that clips its content and shapes its glass. Do not scale a surface that has corners,
  a rim or words.
- Draw a fill or a ring of a moving shape as a colour that the shape clips (`SpotColor.ring(of:width:)`), not as a shape view: a
  shape view is a leaf of layout, and a new shape on each frame lays out the stack that holds it. A clip does not bound the pointer,
  so such a colour takes `contentShape` of the same shape, or no hit testing.
- A fade of many glass surfaces is one layer over them. The ⌘K dim is the one exception: it fades each other card and the
  field by opacity (`SpotMenuDim`), and `make perf ACTION=menu` guards its cost. A glass holds still during a motion it is
  not the subject of, since the system draws a glass again on each frame in which its content or its opacity changes.
- A glass whose shape is a rounded rectangle (`RoundedRectangle`, `SpotRoundShape`, `SpotSurfaceShape`) becomes a layer
  corner, and the system draws it once. A glass of any other shape, such as a path built by `subtracting`, is drawn again on each
  frame of a motion.
- An animatable modifier's output is constant while its view is hidden, since each frame that moves a glass works out its whole
  subtree again, and `visualEffect` does not spare that. A pushed panel card composites before its fade and scale, so its glass sees no
  opacity change, holds still once its fade has hidden it (`SheetPush.pose`), and takes no click.
- Change words by a crossfade of two laid-out copies, not by a reflow.
- Do not put an AppKit view in a view that moves or resizes, except a moving piece of a spot's view (see
  [Drawing](#drawing)) and the text area of a sheet (`MacTextArea`), since SwiftUI's `TextEditor` reads the whole text at each key.
- The model starts a motion where its cause happens, not a view: no `onChange` chain, and no `.animation(_:value:)` on a
  container. A view that is just built lies at its first place for one frame, and its motion starts on the next frame
  (`SpotsHost.nextFrame`), never on the next turn of the queue, which can run before that frame is drawn.
- During a motion, no state is written from a measure, such as `onGeometryChange` or a scroll's geometry. Compute frames
  from the layout's own numbers, and scale the content inside a scroll view, not the scroll view.
- Each spring ends when it looks done. `SpotSpring` runs SwiftUI's spring value for value and finishes once the travel it can
  still make is under `MotionTokens.restFraction` of its own travel, half a point over the longest travel of the panel
  (`SpringEnd`). It reports its logical end on the same frame as the plain spring, and its removal comes sooner.
- Content that reaches a surface during its open or close motion is applied when the motion ends. A close that cuts an open
  short holds the content to the close's end.
- A sheet opens and closes by one rule, whatever its source (`SheetMorph.Source`): a card in sight, or the field for any
  other sheet. The source shows its own look and words, and they fade over the first half of the motion. The sheet's
  content, its title too, fades in from `MotionTokens.contentStart`, softened by `MotionTokens.contentSoftness`, and fades
  out as the progress itself, so a close takes about 125 ms from 90% to 5% (`SheetMorph.contentOpacity(at:isOpen:)`). No part
  pops in when the shape has room for it.
- The field's glass lies uncut under the sheet's glass, drawn by a second `SpotFieldView` below the sheet. It fades once the
  sheet's moving shape holds it by a margin (`SheetMorph.fieldGlassOpacity`, `SheetMorph.clearance`), so one glass shape shows and no
  glass is cut.
- The blur's foot is the lower of the moving shape's foot and the panel's foot, which reaches the sheet's foot while the
  panel fades. The footer sits on it, and a panel card has faded by the time it reaches the card (`WindowFoot`).
- The actions menu is placed from its card's resting frame, never from the card's moving outline, and the card's focus
  grows on the menu's own grow (`isMenuGrown`).
- A sheet that opens over the actions menu folds the menu in the update that shows the sheet, and the menu's foot is
  where the sheet's footer starts. A menu row that another spot runs keeps the menu until its run ends, so whatever
  the run opens takes the menu's place in one motion.
- A step of the flow, a push, a back or a forward, is the same grow motion as a sheet that opens. Its stand-ins, the leaving page and the
  field's copy, give way to the real views when its animation is removed, so the page and the field land where they
  moved to. A press may start the next step once the step is logically complete (`SpotsHost.change(_:_:completion:removal:)`).
  A stand-in draws with the same views as what it stands in for (`SpotFieldPrompt`), so the hand-off shows no change.
- Hide a view that comes back with a mask or with `spotShown`, which keeps it at opacity 0.001, not with opacity 0, which drops its drawing.

### Drawing

A view that moves on its own, such as a liquid, a clock hand or a GIF, keeps each frame within the budget of an
interaction.

- It may move with SwiftUI, such as an animation, keyframes or a `TimelineView`, or in the render server, such as a Core
  Animation animation or a video layer. Its work on the main thread stays within the 4 ms of each frame that
  [Performance](#performance) gives, so only the views that show the moving value read it.
- Live content may sit in a glass.
- A view moves only while its place shows: the panel is shown, its card is in sight, and no sheet, menu, Arrange or
  motion of the panel covers it. The model decides it, and a spot's view reads it as `spot.isShown`.
- Openspot gives a spot's view each moving piece it needs, such as `spot.media`, so a spot never writes AppKit. Such a
  piece is the one AppKit view that may sit in a view that moves.

### Idle and memory

- Nothing wakes while the panel is hidden unless work is due. A sleep has a tolerance, and a write to disk waits to merge
  with others.
- A shipped spot does no work all day; see [core/AGENTS.md](core/AGENTS.md).
- Each buffer, log and cache has a limit in bytes. A kept tail is cut back when it holds twice its limit. A loop that reads a
  stream wraps each pass in `autoreleasepool`.
- Each collection kept per call, page or frame drops an entry when the thing it tracks ends, and has a limit in count.
- The panel stays warm while hidden. Cut the waste around it, not the panel. A view that the panel hides stays built,
  except a spot's own view, which can run work of its own.
- A framework that the panel does not need, such as translation or screen capture, runs in a helper process, not in the app.

### Proving a speed fix

- Choose each fix by one of these rules, and prove it with a count of the work it removes: a test through
  `withObservationTracking` that no reader is told, a count of bodies, or a bench of an optimized build. The test fails first.
- Before a rework, build a throwaway copy with the part's cost removed. Build the rework only when that copy gains more than
  two identical builds differ.
- `make perf` guards against a loss. Run it after a change to a view that moves, interleaved with the commit before and a
  copy of it, since the Mac's load moves the numbers more than most changes do. It fails when the median of dropped frames
  over 40 motions is over 140.
- A fresh reviewer reads the diff before it is called done, for rules the old code kept that the new code drops, readers
  that no longer hear of a change, and views that now run more.

## Tests

- A test proves behaviour through the public surface: inputs in, outputs out.
- Fakes stand in only at I/O: the disk, the process, the clock.
- A test of Core builds each spot it runs, with each kind of part that the real one prints, so a change of the protocol
  never waits on a spot that has not moved. Only a test of one real spot, or a rule over every spot that ships, reads
  `core/`, `store/` or `examples/`.
- Write the failing test first, then the code that passes it.
- Write a script for a test with `writeScript(to:)`. macOS checks a new executable file on its first run, for 150 ms or more.
- Give a test a short pause through a setting, such as `stopPause`, and keep one test of the real time.
- A test of a held frame waits for the hold itself (`SheetOpening.waitingFrames`), never for a count of yields. A test of Core
  names only the rule it proves, since a Shell modifier that applies the rule is out of its reach.
- A test takes its base spring from `SpotSpring(duration:bounce:).base` and writes no curve.
- Wait for a fact, never for a pause. To prove that a stopped thing does nothing more, give its action a long delay, stop it,
  wait for its end, then check.
- A time limit in a test catches a hang or a slow algorithm, not a slow Mac. Give it ten times the normal time or more.
- A test is independent. It writes only in its own folder, ends each process that it starts before it returns, and passes
  alone, in any order and beside any other test class.
- A test is the same on each Mac. It reads no state of the person, such as the home folder, the clipboard or a record in
  `TMPDIR`, no installed app, and no system data whose content changes with macOS. A fake on the `PATH` stands in for a
  tool that changes the Mac, such as `caffeinate` or `system_profiler`.
- Wait with `wait(_:until:)`, which fails with the name of the fact. Give a process its environment as a value, through
  `TestEnvironment`, and never change the environment of the test process.
- Build on the shared helpers: `temporaryFolder()`, `TestSpot`, `FakeHost`, and `PanelCase` for a test of the model.
- A time that decides an outcome, such as a limit, comes from the clock of the runs (`RunClock`), which a test moves with
  `FakeClock`. A test proves a fact, not a speed: a speed goes to `make perf` or a bench.
- `make verify` runs `scripts/check-tests.sh`, which fails on a test that reads the real home or the clipboard, or that
  blocks its thread with a sleep, and on a new `Task.sleep`, `setenv`, `Task.yield`, `ContinuousClock.now` or
  `Date().timeIntervalSince` outside the shared helpers. `scripts/check-core.sh` fails on a new `asyncAfter` in `Core/`
  outside `RunClock`.

## Verify

```sh
make verify                # the checks in scripts/check-*.sh, then the XCTest suite, with test classes in parallel
make test T=SpotRunsTests  # one test class, or a list of them, while you work on it
make store-test S=windows  # the tests of one store spot, or of each one with no S, which make verify skips
make perf N=3              # times a Release sheet that opens and closes 20 times, 3 runs; ACTION picks another motion
make memory N=3           # reads the footprint of a Release app at idle, with Manage, at Settings and at the Store, and the Playground open and closed, then with the panel and each panel sheet opened hidden, 3 runs; fails when the last window close is over BUDGET MB (75)
make film SPOT=caffeinate  # films the open and close of a sheet 10x slower (SLOW=1 for real speed) into .temp/film
make shots                 # saves pictures of the actions menu in the running panel into .temp/shots; ACTION=search TEXT=/translate shoots a typed search
sh scripts/pixel-diff.sh shoot before  # saves pictures of fixed screens, dark and light, into .temp/pixels/before
sh scripts/pixel-diff.sh compare before after  # counts the pixels that differ in each picture, and marks them in .temp/pixels/marks
make settings-fit          # draws a spot's Settings page at its smallest width, and fails when a row reaches its right margin
make docs-images           # shows each example of the docs that has a picture on screen, focused, and takes its image; GuideImageTests fail when one is out of date
make eval-agent LABEL=base # gives each task of scripts/agent-eval/ to claude -p (Sonnet, or MODEL=opus) N=3 times, grades what it did and how it used
                           # the command, into .temp/agent-eval/base; TASKS=calc picks tasks; it costs money
make eval-compare LABELS="base phase1"  # prints the summaries of two eval runs one after the other
```

`make verify` runs `xcodegen generate` before it builds, so the project file matches the folders on disk.

`openspot render` and `openspot check` start the Debug app of their build when it isn't running, and it keeps running
after the command ends. It runs on `.temp/openspot/` of the tree it was built from, whatever `--config` the command
took. Before you finish your work, quit each Debug app you started with that build's `openspot app quit`, with no `--config`.

Each check runs from any folder and takes the repo root as its argument. A check whose rule the code does not meet yet keeps
today's breaks in `scripts/breaks/`. It fails on a new break and on a listed break that is gone, so a fix removes its line. `make perf` is
under "Proving a speed fix".

## Signing

- The team is `NNK86LQK58` (set in `app/project.yml`). Local builds use ad-hoc signing (`CODE_SIGN_IDENTITY "-"`).
- Do not commit a signing identity or a provisioning profile.
- `make dev-sign` keeps the permissions of a Debug build across builds ([Change the app](CONTRIBUTING.md#change-the-app)). It writes
  the identity into the git-ignored `app/Local.xcconfig`.

## A local build of main

A local build puts the newest `main` on your Mac before a release holds it. Build it in a throwaway `git worktree`, so
that your own checkout stays as it is:

```sh
(cd app && xcodegen generate >/dev/null)
xcodebuild -project app/Openspot.xcodeproj -scheme Openspot -configuration Release -destination 'platform=macOS' \
  -derivedDataPath .temp/local ONLY_ACTIVE_ARCH=YES build \
  CURRENT_PROJECT_VERSION=$(git rev-list --count HEAD) \
  UPDATE_PUBLIC_KEY=$(defaults read /Applications/Openspot.app/Contents/Info SUPublicEDKey) \
  CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO
osascript -e 'quit app "Openspot"'
rm -rf /Applications/Openspot.app && ditto .temp/local/Build/Products/Release/Openspot.app /Applications/Openspot.app
open /Applications/Openspot.app
```

- `CURRENT_PROJECT_VERSION` numbers the build by its count of commits, as `make release` does. The updater then keeps it
  until a release of a later commit replaces it.
- `UPDATE_PUBLIC_KEY` takes the key of the installed release, so that the build still checks for updates.
- The build is signed ad hoc ([Signing](#signing)), so macOS may ask again for a permission that the release had.

Xcode 26.5, with Swift 6.3.2, fails on `main` in two places. Patch only the throwaway copy, never a commit, in a way that
changes nothing on macOS 26:

- `main` calls an API of the macOS 27 SDK, such as `concentricCornerRadii`, behind `if #available(macOS 27.0, *)`. Replace
  that block with its fallback, since it never runs on macOS 26.
- The compiler crashes in IR generation, on a reabstraction thunk, when a `@MainActor @Sendable` function value is passed
  as a closure, such as `Binding(get: { text }, set: onSearch)`. Pass a closure that calls it: `set: { onSearch($0) }`.

## Release

```sh
make release V=1.2.3         # verify, build, notarize, then publish a GitHub release with the DMG and the update feed
make release-build V=1.2.3   # only the signed DMG in .temp/release
```

- Release from a clean `main` that matches `origin/main`.
- The Keychain must hold the update key (Sparkle account `openspot`) and the notary login (profile `openspot`). A release
  stops and names the command for each one that is missing.
- Published apps read the feed URL and the public key, so do not change the bundle ID, the team or the key.
