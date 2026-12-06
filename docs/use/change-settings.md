# Change Settings

Settings is one window with every setting of Openspot and of its spots.

To open it, search for Settings in the panel and press Return, or press `⌘,` in the panel. `⌘,` on a card opens it at
that spot.

The sidebar holds your account, then the pages of Openspot, then a page for each spot:

| Page            | Holds                                                                                          |
| --------------- | ---------------------------------------------------------------------------------------------- |
| Account         | The account that signs what you share; see [The account](../../TRUST.md#the-account).         |
| Needs Attention | Each spot that can't run yet, with Allow…. It shows only when something waits.                 |
| General         | Open at login, Use openspot in Terminal, and Developer, folded: slow motion and handle registries. |
| Keyboard        | Every shortcut of Openspot and of its spots, on a map. A key that two of them use shows in red. |
| Appearance      | The themes, on your wallpaper. Click a theme to use it.                                        |
| Privacy         | What macOS gives Openspot, and the spots that use each access.                                 |
| Context Menu    | The order of the actions that ⌘K shows on a link, a text or a file.                            |
| A spot          | Its live card, its settings, Where It Shows, its shortcuts and the access it uses.             |

## Change a value

- Click a key, then type the new key. Press Esc to keep the old one, or `⌫` to remove it. A key is a shortcut such as
  `ctrl+option+k`, a shake, or a tap of one modifier, such as `option`.
- A switch changes at once.
- A field keeps its value when you press Return. An empty field removes the value.

## Find a setting

- The search field at the top of the sidebar finds a row in every section. Click a result to open its page.
- The panel's search finds each row too. Return on one opens Settings at the row.
- `openspot app settings --at <where>` opens Settings at a place, such as `access/screen`, `spot/notes` or `keys`.
- `openspot setting list` prints each row. `openspot setting set` changes the same values: `menubar`, `window`,
  `open`, `float` and `key.<action>` of a spot, and `attachment`, which
  [Show beside the search field](hand-to-a-spot.md#show-beside-the-search-field) sets.

## Let a spot use what it needs

A spot runs with each use it declares, or not at all. Settings › Access lists each spot that can't run under Needs you,
with one line of what it lacks.

1. Press Allow… next to the spot. An alert shows what the spot needs and why.
2. Press Allow. macOS shows its question or its switch.
3. Turn the access on. The panel comes back at the next access, which waits for your press.

When the last access is on, the spot opens.

Allow… also allows a use that a spot tried but its `spot.toml` doesn't name, such as `network`.
`openspot spot allow <id> <use>` does the same in Terminal.

[Trust in Openspot](../../TRUST.md#settings--access) says what each state means and what Openspot passes to a spot.

## Start over

Forget everything removes all that Openspot keeps, and leaves the app.

1. Search for Forget everything and press Return. The page lists what goes. Esc keeps everything.
2. Press Forget everything. It waits behind a toast you can undo.
3. Use Touch ID or type your password.

Openspot moves your spots, settings, history and caches to the Trash. It removes your account key and your spots'
secrets from the Keychain, and quits. Its next start is a first start.

The key also leaves your other Macs, since it syncs through iCloud Keychain. While your account's words are not backed
up, the page says so, and Back up my words opens your account in Settings.
