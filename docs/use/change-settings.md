# Change Settings

Settings holds every setting of Openspot and of your spots. It opens over Arrange, in the middle of the screen, and it
doesn't move or resize. Press Esc or click outside it to close it, and you're back in Arrange.
When a page opens macOS System Settings, for a permission, Arrange steps aside. It comes back on the same page when
you return to Openspot, or when the permission is turned on.

To open Settings, press `⌘,` in the panel, or search for Settings and press Return. On a card, `⌘,` opens Settings at
that spot.

In Arrange, click one of your spots to open its page at the Settings tab, or a store card to open it at About. About shows
what the spot does, its samples and who signed it, with Install for a spot you don't have yet.

The tabs across the top hold your account, the pages of Openspot, and Spots, which lists your spots beside the settings of the one you pick. Search is at the end of the tabs, and `⌘F` goes to it:

| Page            | Holds                                                                                          |
| --------------- | ---------------------------------------------------------------------------------------------- |
| Account         | The account that signs what you share; see [The account](../../TRUST.md#the-account).         |
| Needs Attention | Each spot that can't run yet, with Allow…. It shows only when something waits.                 |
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
- A text field keeps its value when you press Return. An empty field removes the value.

## Find a setting

- To find a row in any section, type in the search field at the top of the sidebar. Click a result to open its page.
- The panel's search finds each row too. Press Return on one to open Settings at that row.
- `openspot app settings --at <where>` opens Settings at a place, such as `access/screen`, `spot/notes` or `keys`.
- `openspot setting list` prints each row. `openspot setting set` changes the same values: a spot's `menubar`, `window`,
  `open`, `float` and `key.<action>`, and `attachment`, which
  [Show beside the search field](hand-to-a-spot.md#show-beside-the-search-field) sets.

## Let a spot use what it needs

A spot runs with every use it declares, or not at all. The Needs Attention page of Settings lists each spot that can't run,
with one line about what it lacks.

1. Click Allow… next to the spot, or press its card in the panel. Openspot shows what the spot needs and why.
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
