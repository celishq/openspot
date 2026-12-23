# Change Settings

Settings holds every setting of Openspot and of your spots. It opens in the Hub window, with the panel in a pane at its
right. To finish, close the window, and the panel goes back to its place. When a page opens System Settings for a
permission, the Hub stays open on the same page behind it.

To open Settings, press `⌘,` in the panel, press the Settings card, or search for Settings and press Return. To open it
at one spot, press `⌘,` on its card. To put the Settings card on the panel, choose Add to Panel in its `⌘K` menu.

The Settings tab, first at the top of the list at the left, holds Account and Openspot's own pages. The Spots tab lists
your spots, with New Spot… in the + menu at its foot. Choose a row to see its page in the middle.
[Manage a spot you have](store.md#manage-a-spot-you-have) says what a spot's page shows.

| Page            | Holds                                                                                          |
| --------------- | ---------------------------------------------------------------------------------------------- |
| Account         | The account that signs what you share; see [Manage your account](account.md).         |
| General         | Open at login, Update automatically, Use openspot in Terminal, Keep your place and Time to undo. |
| Keyboard        | Every shortcut of Openspot and your spots, on a keyboard. To see the shortcuts of a modifier key, click it or hold it. A key with an icon belongs to that spot. A shortcut that two of them use shows in orange, unless they take turns. To see what any other key does, or why you can't use it, point at it. To give a free key an action, click it. |
| Appearance      | The themes, on your wallpaper. Click a theme to use it.                                        |
| Privacy         | What macOS gives Openspot, and the spots that use each permission.                             |
| Context Menu    | The order of the actions that `⌘K` shows on a link, text or a file.                            |
| Channels        | Your private addresses; see [Send anything to your Mac](channels.md).                          |
| Developer       | Slow motion and the servers of Openspot; see [Choose the servers of Openspot](#choose-the-servers-of-openspot). |
| A spot          | Its live card, its settings, Open It, the permissions it uses and About.                       |

## Change a value

- To change a shortcut, click it and press the new one. To keep the old one, press Esc. To remove it, press `⌫`.
- To switch between a few actions of one spot with one shortcut, such as the zones of Windows, give each of them that
  shortcut. Each press takes the next one.
- A shortcut can be a key combination such as `⌃⌥K`, a shake, or a tap of one modifier key, such as `⌥`. A key
  with only `⌘` stays with your apps, so add `⌥`, `⌃` or `⇧` to it.
- The shortcuts under In the Panel work only while the panel is open. You can change the ones that open a spot, such as
  the Timeline.
- A switch takes effect at once.
- To choose where a spot shows, use the switches under Open It; see
  [Choose where a spot shows](the-panel.md#choose-where-a-spot-shows).
- Some spots let you change their actions, such as the zones of Windows. Under Actions, click an icon to change what the
  action does, or click its name to rename it. `⌘Z` brings back an action you remove.
- A text field keeps its value when you press Return. An empty field removes the value.

## Choose when Openspot updates

Openspot downloads each new version by itself, and the Updates card restarts into it. To decide yourself, turn off
Update automatically in General. Openspot then looks for a new version once a day and shows it on the Updates card, but
downloads it only when you press the card.

## Find a setting

To find a row, type in the search field at the foot of the list, then click a result to open its page. The search finds
what the open tab holds: the rows of Settings, your spots, or the spots of the Store.

- The panel's search finds each row too. To open Settings at a row, press Return on it.
- In Terminal, `openspot app settings --at <where>` opens Settings at a place, and `openspot setting list` prints each
  row; see [app settings](../reference/commands-panel.md#app-settings).
- `openspot setting set` changes the same values: a spot's `menubar`, `open`, `float` and `key.<action>`, and
  `attachment`, which [Show beside the search field](hand-to-a-spot.md#show-beside-the-search-field) sets.

## Let a spot use what it needs

Some spots need a permission from macOS before they can run, such as Screen Recording. A spot runs with every permission
it asks for, or not at all. Needs You, near the top of the Spots tab, lists each spot that can't run, with one line
about what it lacks.

1. Choose the spot and click Allow… at the top of its details, or press its card in the panel. Openspot shows what the spot needs and why.
2. Click Allow, or Open System Settings for a permission whose switch is there. The panel hides, and macOS shows its question or its switch. Under System Settings, a small window holds Openspot: drag it into the list, or turn its switch on.
3. Turn the permission on. The panel comes back at the next permission, which waits for you to click Allow.

When the last permission is on, a spot with a view opens.

- Screen Recording needs Openspot to restart. Its first click opens its switch, then the step offers Quit & Reopen, and Openspot asks again at the same step.
- If Screen Recording is still off after the restart, remove Openspot from the list with −, then turn it on again. A switch that an older copy of Openspot turned on doesn't count.
- To stop asking, click Not Now or press Esc.
- In Terminal, `openspot access grant <id>` starts the same steps.

Allow… also allows what a spot tried but didn't ask for, such as the network. In Terminal,
`openspot spot allow <id> <use>` does the same.

A spot that can't run yet shows a lock on its card. When you press the card, the panel asks for the permission it lacks.
If the spot tried a use it didn't name, pressing the card opens Settings at the spot. When only one action of a spot
needs a permission, such as Paste, the spot still opens, and the action shows a lock in its `⌘K` menu until macOS grants
the permission.

Privacy lists each permission that a spot needs, the spots that need it, and whether macOS allows it. The permissions
that no spot needs fold into one row. [The sandbox](../reference/sandbox.md) says what a spot can reach once it runs.

## Start over

Use this before you pass your Mac on, or to set Openspot up again from the start. Forget everything erases all that
Openspot keeps, and quits the app.

1. Search for Forget everything and press Return. The sheet lists what goes. To keep everything, press Esc.
2. Click Forget everything. It waits behind a toast that you can undo.
3. Use Touch ID or enter your password.

Openspot moves your spots, settings, history and caches to the Trash. It removes your account key and your spots'
secrets from the Keychain, then quits. The next time you open it, it starts as if for the first time.

> **Important**
> If Keep in iCloud Keychain is on in Settings › Account, your key also leaves your other Macs. If it's off, this Mac holds
> your only key, and just your 12 words bring your account back. If your account's words aren't backed
> up, the sheet says so, and Back up my words opens your account in Settings.

## Choose the servers of Openspot

Settings › Developer names each server that Openspot reaches. Openspot's own shows Default.

- **Handle registries** confirm a handle, in order, after the default. To add one, type its domain and click Add Registry.
- **Stores** each show in their own section of the Store. To add one, type its relay and its Blossom server, and click
  Add Store.
- **Channels** is where your new [channels](channels.md) take messages. A channel stays on the server it was made on. To use your own server, type its address and click Use. An address
  with no `https://` reads as https, and `localhost` with a port reads as http. To go back to Openspot's, click Reset.

To remove a registry or a store, click its trash button. To replace the default store, add `default = true` to its
`[[stores]]` table in `config.toml`. A server that the environment sets, such as with
`OPENSPOT_RELAY`, says so under its row, and you can't change it here. A change takes effect at once.
