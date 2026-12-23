# The sandbox

Each spot runs in a sandbox, which limits whether it reaches the network and which of your files it reads and writes.
[Trust in Openspot](../../TRUST.md) says why it splits reading from sending.

## What a spot can reach

- A spot that lists its sites in `[uses.network]` reaches only those, through Openspot, and the review lists each under
  Sends.
- A spot can't reach the network unless it names the network as a use. Without it, the spot can't look up the address
  of a name either, since a lookup can carry what it read.
- A picture from the web is a request too, so Openspot shows one only when the spot may reach its site: none without `network`, and only
  those of its sites when it lists them. A spot's own view shows none.
- A spot can't open a link or an app by itself unless it names `browser`, or `network` for any site, since a link sends what it holds. It opens a
  file, an app or a pane of System Settings with [`openspot file open`](commands-keep.md#file-open).
- A spot can't register with macOS as an app unless it names `overlay`. Without it, a window that the spot draws gets no
  focus. Any spot can ask Openspot which apps are open, with [`openspot apps list`](commands-mac.md#apps-list).
- No spot reaches the clipboard by itself, such as with `pbcopy`. It copies with
  [`openspot clipboard copy`](commands-work.md#clipboard-copy), which needs the use `clipboard`, and reads with
  [`openspot clipboard read`](commands-work.md#clipboard-read), which needs `clipboard-read`.
- Each spot has its own temporary folder, as `TMPDIR`. It can't read or write the data or temporary folder of another
  spot.
- No spot reads or writes the vault, even one that lists your home folder in `files`: your keychains, your SSH and GPG
  keys, the folders of wallet apps, such as Electrum, Exodus, Ledger Live, Trezor Suite, Sparrow and Bitcoin Core, and
  the folders of browsers, where wallet extensions such as MetaMask keep their vaults, with your cookies and saved logins.
- A spot reads nothing in your home folder or on another disk but its own folder, its data and temporary folders, the
  folders that its Settings list, the folders on its `PATH`, a file or folder you pick in its Settings, and the files
  you give it, such as a drop.
- A spot writes only to its data folder, the temporary and cache folders of macOS, the folders that its Settings list,
  and a file or folder you pick in its Settings. While that list holds a folder, the spot can also write to the Trash. A
  spot that lists your home folder can write anywhere. A spot with the use `screen` or `record` can also write to the
  Desktop, Movies and the screenshots folder.
- An `openspot` command reads and writes a file for a spot only where the spot could itself.
- A spot reaches no Bluetooth device unless it names Bluetooth as a use.
- macOS refuses each Apple event that a sandboxed spot sends, so it can't control another app with `osascript`.
- The sandbox stops nothing else. A spot can still read the files of the system and start programs.

> **Important**
> A spot that names full access runs outside the sandbox. Its page in the Store warns you before you install it, and
> names who signed it.

## A use the spot didn't name

When a spot tries a use it didn't name, the call fails. Openspot tells you once a day, and the spot shows Needs
permission in Settings until you allow it; see [Let a spot use what it needs](../use/change-settings.md#let-a-spot-use-what-it-needs).

- You can allow a use only for a spot that `openspot spot add` added. For a spot you made, add the use to its
  `spot.toml`.
- Only you can allow a use, in Settings or in Terminal. A spot can't allow one for itself.
- [The table of uses](spot-toml.md#uses) lists exactly what each use allows, and the macOS permissions its calls need.
  [Who may call](spot-toml.md#who-may-call) says which programs can reach Openspot.

## Secrets and macOS permissions

A secret setting, such as a token, stays in the Keychain. Only its own spot can read it, and only its row in Settings can
change it. The row shows it to you after Touch ID or your password, which holds for 5 minutes, and a copy of it leaves
the clipboard after 1 minute. Openspot removes it when it removes the spot.

macOS grants each permission, such as Screen Recording, to Openspot as a whole. Openspot passes it on only to the spots
whose calls need it. To take a permission away from one spot, remove the spot. To take it away from every spot, turn it
off in System Settings.
