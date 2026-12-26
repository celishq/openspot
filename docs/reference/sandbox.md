# The sandbox

Your spot runs in a sandbox, which limits what it reaches on the network and on the Mac.
[Trust in Openspot](../../TRUST.md) says why it splits reading from sending.

## What a spot can reach

| A spot reaches                 | Without a use                                      | Opened by                                          |
| ------------------------------ | -------------------------------------------------- | -------------------------------------------------- |
| The network                    | Nothing, not even the address of a name, since a lookup can carry what your spot read. | `network`: any site, or only those of [`[uses.network]`](spot-toml.md#usesnetwork), through Openspot. |
| A picture from the web         | None, since it's a request too.                    | `network`, for the sites your spot may reach. A spot's own view shows none. |
| A link                         | Any, when your spot reads nothing of people's and lists no sites in `[uses.open]`. Otherwise none, since a link sends what it holds. | `open`, or `network` for any site |
| A file or an app               | Any, with [`open`](commands-keep.md#open). | No use |
| macOS, as an app               | No, so a window that your spot draws gets no focus. [`openspot apps list`](commands-mac.md#apps-list) says which apps are open. | `overlay` |
| The clipboard, by itself       | No. `pbcopy` and `pbpaste` go through Openspot, as [`openspot clipboard copy`](commands-work.md#clipboard-copy) and [`clipboard read`](commands-work.md#clipboard-read), and take no flag. Only a spot with `clipboard-read` may read. | No use |
| A Bluetooth device             | None.                                              | `bluetooth`                                        |
| Another app, by an Apple event | None: macOS refuses each one, such as from `osascript`. | `full-access`                                 |
| The files it reads             | Those of the system, its own folder, its data and temporary folders, the folders on its `PATH`, a file or folder people pick in its Settings, and the files they give it, such as a drop. Nothing else in the home folder or on another disk. | [`files`](spot-toml.md#files), and the folders people list in its Settings |
| The files it writes            | Its data folder, the temporary and cache folders of macOS, and a file or folder people pick in its Settings, unless [that setting](spot-toml.md#an-input) has `writes = false`. | `files` adds its folders and the Trash, and `["~"]` lets it write anywhere. `screen` or `record` adds the Desktop, Movies and the screenshots folder. |
| The data and temporary folder of another spot | None.                               | `full-access`                                      |
| The vault                      | None.                                              | `full-access`                                      |

- The vault is people's keychains, their SSH and GPG keys, the folders of wallet apps, such as Electrum, Exodus, Ledger
  Live, Trezor Suite, Sparrow and Bitcoin Core, and the folders of browsers, with their cookies, saved logins and wallet
  extensions, such as MetaMask. `files` never opens it, not even with `["~"]`.
- Your spot's own temporary folder is `TMPDIR`.
- An `openspot` command reads and writes a file for your spot only where the spot could itself.
- The sandbox stops nothing else, so a spot can start programs.
- A spot with `full-access` runs outside the sandbox. Its page in the Store warns people before they install it, and
  names who signed it.

## A use the spot didn't name

When your spot tries a use it didn't name, the call fails. Openspot tells people once a day for each spot and use, and the
spot shows Needs permission in Settings until they allow it; see
[Let a spot use what it needs](../use/change-settings.md#let-a-spot-use-what-it-needs).

- People can allow a use only for a spot that `openspot spot add` added, in Settings or in Terminal. A spot can't allow one
  for itself.
- For a spot you made, add the use to its `spot.toml`. [The table of uses](spot-toml.md#uses) lists what each one opens.

## macOS permissions

macOS grants each permission, such as Screen Recording, to Openspot as a whole. Openspot passes it on only to the spots
whose calls need it. To take a permission away from one spot, people remove the spot. To take it away from every spot,
they turn it off in System Settings.
