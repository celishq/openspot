# Change Settings

Settings holds every setting of Openspot and of your spots, in one window.

To open Settings, press `⌘,` in the panel, or search for Settings and press Return. To open it at one spot, press `⌘,`
on its card.

The sidebar lists your account, then the pages of Openspot, then a page for each spot:

| Page            | Holds                                                                                          |
| --------------- | ---------------------------------------------------------------------------------------------- |
| Account         | The account that signs what you share; see [Manage your account](account.md).         |
| Needs Attention | Each spot that can't run yet, with Allow…. It shows only when something waits.                 |
| General         | Open at login, Use openspot in Terminal, Keep your place, Time to undo, and Developer, folded: slow motion and handle registries. |
| Keyboard        | Every shortcut of Openspot and your spots, on a map. A shortcut that two of them use shows in red. |
| Appearance      | The themes, on your wallpaper. Click a theme to use it.                                        |
| Privacy         | What macOS gives Openspot, and the spots that use each permission.                             |
| Context Menu    | The order of the actions that `⌘K` shows on a link, text or a file.                            |
| A spot          | Its live card, its settings, Where It Shows, its shortcuts and the permissions it uses.        |

## Change a value

- To change a shortcut, click it and press the new one. To keep the old one, press Esc. To remove it, press `⌫`.
- A shortcut can be a key combination such as `⌃⌥K`, a shake, or a tap of one modifier key, such as `⌥`.
- A switch takes effect at once.
- A text field keeps its value when you press Return. An empty field removes the value.

## Find a setting

With a page for each of your spots, the sidebar grows long. To find a row in any page, type in the search field at the
top of the sidebar, then click a result to open its page.

- The panel's search finds each row too. To open Settings at a row, press Return on it.
- In Terminal, `openspot app settings --at <where>` opens Settings at a place, and `openspot setting list` prints each
  row; see [app settings](../reference/commands-panel.md#app-settings).
- `openspot setting set` changes the same values: a spot's `menubar`, `window`, `open`, `float` and `key.<action>`, and
  `attachment`, which [Show beside the search field](hand-to-a-spot.md#show-beside-the-search-field) sets.

## Let a spot use what it needs

Some spots need a permission from macOS before they can run, such as Screen Recording. A spot runs with every permission
it asks for, or not at all. Needs Attention lists each spot that can't run, with one line about what it lacks.

1. Click Allow… next to the spot, or press its card in the panel. Openspot shows what the spot needs and why.
2. Click Allow. The panel hides, and macOS shows its question or its switch.
3. Turn the permission on. The panel comes back at the next permission, which waits for you to click Allow.

When the last permission is on, a spot with a view opens.

- Screen Recording needs Openspot to restart, so its step offers Quit & Reopen. Openspot asks again at the same step.
- To stop asking, click Not Now or press Esc.
- In Terminal, `openspot access grant <id>` starts the same steps.

Allow… also allows what a spot tried but didn't ask for, such as the network. In Terminal,
`openspot spot allow <id> <use>` does the same.

[Trust in Openspot](../../TRUST.md#needs-attention-and-privacy) explains each state of a spot.

## Start over

Use this before you pass your Mac on, or to set Openspot up again from the start. Forget everything erases all that
Openspot keeps, and quits the app.

1. Search for Forget everything and press Return. The sheet lists what goes. To keep everything, press Esc.
2. Click Forget everything. It waits behind a toast that you can undo.
3. Use Touch ID or enter your password.

Openspot moves your spots, settings, history and caches to the Trash. It removes your account key and your spots'
secrets from the Keychain, then quits. The next time you open it, it starts as if for the first time.

> **Important**
> Your key also leaves your other Macs, because it syncs through iCloud Keychain. If your account's words aren't backed
> up, the sheet says so, and Back up my words opens your account in Settings.
