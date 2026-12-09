# Change Settings

Settings holds every setting of Openspot and of your spots. It's in the Library window, which holds the panel in a
pane at its left. Close the window to finish, and the panel goes back to its place.
When a page opens macOS System Settings, for a permission, the Library stays open on the same page behind it.

To open Settings, press `⌘,` in the panel, or search for Settings and press Return. On a card, `⌘,` opens Settings at
that spot.

The Library tab of the list at the left starts with Openspot, which holds Account and Openspot's own General, Keyboard,
Appearance, Privacy and Context Menu, then lists your spots, with New Spot… in the bar at its bottom. Click Openspot to fold it. Choose a row, and the
details in the middle show its settings. A search keeps each of these rows that it matches. A spot's details start with its card, which you can drag onto
the panel, then its name, its author and version, and its main button, such as Add to Panel or Allow…. A spot that can't go on
the panel, such as Clipboard, shows the search field it works from in place of its card. They end with
Information, folded, which shows its author, version, the day it was updated, who signed it and its files. The toolbar holds Back,
Forward and ⋯, and names the spot once you scroll past its card. The search at the top of the list finds your spots and each row of
Settings, and the Store tab's search finds the spots of the Store:

| Page            | Holds                                                                                          |
| --------------- | ---------------------------------------------------------------------------------------------- |
| Account         | The account that signs what you share; see [The account](../../TRUST.md#the-account).         |
| Needs you       | Each spot that can't run yet, with Allow…. It shows only when something waits.                 |
| General         | Open at login, Use openspot in Terminal, and Developer, folded: slow motion and handle registries. |
| Keyboard        | Every shortcut of Openspot and your spots, on a map. A shortcut that two of them use shows in red. |
| Appearance      | The themes, on your wallpaper. Click a theme to use it.                                        |
| Privacy         | What macOS gives Openspot, and the spots that use each permission.                             |
| Context Menu    | The order of the actions that ⌘K shows on a link, text or a file.                              |
| A spot          | Its live card, its settings, Where It Shows, its shortcuts and the permissions it uses.      |

## Change a value

- To change a shortcut, click it and press the new one. Press Esc to keep the old one, or `⌫` to remove it. A shortcut
  can be a key combination such as `ctrl+option+k`, a shake, or a tap of one modifier key, such as `option`.
- A switch takes effect at once.
- To see a place before you turn it on, point at its row under Where It Shows. Menu Bar shows the spot's icon in the
  menu bar, and Float outlines where the float opens; click Try to open it. Search, Items in Search, Search Field and
  Context Menu show that moment on the panel beside the page. Pointing changes nothing.
- A text field keeps its value when you press Return. An empty field removes the value.

## Find a setting

- To find a row in any section, type in the search field at the top of the list. Click a result to open its page.
- The panel's search finds each row too. Press Return on one to open Settings at that row.
- `openspot app settings --at <where>` opens Settings at a place, such as `access/screen`, `spot/notes` or `keys`.
- `openspot setting list` prints each row. `openspot setting set` changes the same values: a spot's `menubar`, `open`,
  `float` and `key.<action>`, and `attachment`, which
  [Show beside the search field](hand-to-a-spot.md#show-beside-the-search-field) sets.

## Let a spot use what it needs

A spot runs with every use it declares, or not at all. Needs You, near the top of the list of the Library window, lists each spot that
can't run, with one line about what it lacks.

1. Choose the spot and click Allow… at the top of its details, or press its card in the panel. Openspot shows what the spot needs and why.
2. Click Allow. The panel hides, and macOS shows its question or its switch.
3. Turn the permission on. The panel comes back at the next permission, which waits for you to click Allow.

When the last permission is on, a spot with a view opens. Screen Recording needs Openspot to restart, so its step offers Quit
& Reopen, and Openspot asks again at the same step. Not Now or Esc stops asking. In Terminal, `openspot access grant <id>`
starts the same steps.

Allow… also allows a use that a spot tried but its `spot.toml` doesn't name, such as `network`. In Terminal,
`openspot spot allow <id> <use>` does the same.

[Trust in Openspot](../../TRUST.md#needs-attention-and-privacy) explains each state and what Openspot passes to a spot.

## Start over

Forget everything erases all that Openspot keeps, and quits the app.

1. Search for Forget everything and press Return. The sheet lists what goes. Press Esc to keep everything.
2. Click Forget everything. It waits behind a message that you can undo.
3. Use Touch ID or enter your password.

Openspot moves your spots, settings, history and caches to the Trash. It removes your account key and your spots'
secrets from the Keychain, then quits. The next time you open it, it starts as if for the first time.

Your key also leaves your other Macs, because it syncs through iCloud Keychain. If your account's words aren't backed
up, the sheet says so, and Back up my words opens your account in Settings.
