# Trust in Openspot

A spot runs with your rights, so Openspot shows you what each spot can do before you add it.

Each spot names what it uses, and why. Coffee, for example, quits Openspot when your coffee is done, so it names the
app use with the reason "Quits Openspot when your coffee is done."

Openspot doesn't stop you with questions in daily use. Instead, it shows you what a spot can do when you add or update
it, and blocks each use the spot didn't name. A sandbox limits what the spot can reach, and a signature names who made
each version.

## A spot reads or sends

Each spot reads your things or sends to the world, and to do both it names each folder it reads and each site it sends
to. Openspot works out the spot's level from its `spot.toml`, shows it first in the review, on the spot's page and on its
tile in the Store, and the sandbox holds the spot to it:

- **Keeps to itself.** It can't read your files or reach the internet, and gets only what you give it. The Store shows
  no mark for it.
- **Reads.** It reads the folders it names, or your clipboard, screen, calendars, reminders, windows or what you're
  working on. It has no way to send anything.
- **Sends.** It can reach the internet, or only the sites it names. It can't read your files, and gets only what you
  give it.
- **Reads and sends.** It names each folder it reads and each site it sends to. `openspot check spots` fails on a spot
  that reads and can reach any site.
- **Full access.** It runs outside the sandbox, so it can do everything you can. So does a spot that may back up or
  restore Openspot or install an update, and one whose [own view](docs/further/views.md) Openspot can't check.

What you give a spot counts as neither: what you type, select, drop or paste into it, and a file or folder you pick in
its Settings. A spot never gains power through another spot: Openspot refuses a call through a binding, and drops an
event, between two spots that together would read and send.

## The review before an add

Before you add a spot, Openspot reads its code and shows you what it can do. It reads the code, not the readme. The
review warns you, but it never blocks the add.

- **Uses** lists what the spot says it uses, such as the clipboard or the network. A spot that names no use and does
  none of the things below shows No Mac features. A spot that names no use but does some of them shows None declared.
- **Runs on** names the server that runs the spot, when its program isn't on your Mac. Each word you give the spot,
  with what you typed or selected, goes to that server.
- **Permissions** lists the macOS permissions that those uses need.
- **Authorizes as you to** lists each server the spot authorizes to with your account. That server then knows the request
  comes from you. See [[uses.network]](docs/reference/spot-toml.md#usesnetwork).
- **Binds** lists each other spot it can call. A bound spot that isn't installed and doesn't come with Openspot shows
  as not installed.
- **Can also** lists what the code seems to do but doesn't name: the network, `rm`, `screencapture`, `pbcopy` or
  `pbpaste`, the microphone or camera, another program it starts, and another app it drives with `osascript`.
- **Runs by itself** says what the spot runs without you, or Runs only when you use it.
- **Draws** shows for a spot with [its own view](docs/further/views.md). Openspot builds the view from its source and
  checks that it only draws: it reads no file, reaches no site, starts no program and touches no memory directly. A view
  that does more fails to build and shows why. On a Mac without the Command Line Tools, Openspot can't build or check a
  view, so it draws the program the author built, and the spot shows as Full access. Before you install the spot,
  Openspot runs none of its view and shows the spot's plain card.

A spot's page in the Hub says the same facts under What It Can Do, in four rows that every spot shows in the same
order:

- **Reads** names each folder and each thing of yours the spot reads, such as your clipboard, or Nothing.
- **Sends** names each site, server or app it sends to, or Nothing.
- **Runs** says when it runs by itself, or Only when you use it.
- **Also** lists everything else it does, such as Copies to your clipboard or Deletes only its own files.

Each fact shows once, with the reason the spot gives for it and the mark of the macOS permission it needs. A spot with
Full access reads everything you can and sends anywhere, so its page doesn't list what its code does one by one.

### A file Openspot can't show

The review names each file that Openspot can't show as text, such as the program of a compiled spot or a built view.
It says that such a file can do everything you can. For a built view, it also says that the source beside it may not
match.

A compiled spot runs the program in its folder, and Openspot can't prove that the program comes from its source.
[The program](docs/reference/spot-toml.md#the-program) says what a share and a fork hold and build, and
[The check](docs/reference/spot-file.md#the-check) why a program changed after signing fails.

### An install from a store

Get on a spot's page and `openspot store get` show the same review before Openspot copies the spot's folder.

- In the app, a spot's page is the review, so its Get copies at once. If the spot changed since the page showed it,
  the page shows it again and copies nothing.
- A spot you drag from the Store onto the panel installs at once, unless no one signed it, it has Full access or it runs
  by itself. Then Openspot asks first, with its author and each of these warnings. Review opens its page, and Cancel adds
  nothing.
- If the spot's id clashes with one of yours, Openspot asks whether to replace yours or keep both.
- In Terminal, `openspot store get` prints the same review, and copies a spot it warns of only with `--yes`; see
  [`store get`](docs/reference/commands-spots.md#store-get).
- After you install a spot in the app, if it lacks a permission listed under Permissions, it opens its request in the
  panel.

### Updates

A spot that `store get` installed updates from the relay store. While its files are as they came, a newer version
applies when the Store or `openspot store list` reads the store, or when you run `openspot store update`.

A spot you imported from a folder or GitHub takes no update, since Openspot never reads the folder or checks GitHub
again. To take a newer version, import it again.

- The review of an update names only what the update adds.
- An update that asks for nothing new applies quietly.
- An update with a new use, authorize host, binding, Can also or Runs by itself waits for `--yes`. So does an update that removes an
  action another installed spot binds, or that makes one of its inputs required with no default. The review names each
  such spot.
- A spot you edited takes no update. `store list` marks it `edited`, and `openspot store revert` moves your copy to the
  Trash and puts the store's version in its place.

### A spot that had no review

A spot that runs on a schedule and reached your spots folder by hand, not by an install, had no review. Before its first
scheduled run, a toast asks you to allow it, and the run waits for your click. Openspot remembers your yes.

## Uses

When a spot tries a use it didn't name, the call fails. Openspot tells you once a day, and the spot shows Needs
permission in Settings until you allow it; see [Let a spot use what it was refused](#let-a-spot-use-what-it-was-refused).

- A secret setting, such as a token, stays in the Keychain. Only its own spot can read it, and only its row in Settings
  can change it. The row shows it to you after Touch ID or your password, which holds for 5 minutes, and a copy of it
  leaves the clipboard after 1 minute. Openspot removes it when it removes the spot.
- [The table of uses](docs/reference/spot-toml.md#uses) lists exactly what each use allows,
  and [Who may call](docs/reference/spot-toml.md#who-may-call) which programs can reach Openspot.

## What macOS gives Openspot

macOS grants each permission, such as Screen Recording, to Openspot as a whole. Openspot passes it on only to the spots
whose calls need it.

[The table of uses](docs/reference/spot-toml.md#uses) lists the permissions that the calls of each use need.

When only one action of a spot needs a permission, such as Paste, the spot still opens. The action shows a lock in its
`⌘K` menu until macOS grants the permission. When you press the action, it asks for the permission and runs nothing.

## Needs Attention and Privacy

Two pages of Settings show which spots can't run yet, and what macOS grants Openspot. You grant a permission when you
press a spot, so these pages serve as a record.

- **Needs You** sits at the top of the Spots tab of the Hub window, and shows only when something waits. It lists
  each spot that can't run, with Allow… and one grey line that says what the spot lacks.
- **Privacy** lists each permission that a spot needs, the spots that need it, and whether macOS allows it. The
  permissions that no spot needs fold into one row.

A spot is in one of two states:

| State            | Means                                                                                         |
| ---------------- | --------------------------------------------------------------------------------------------- |
| Ready            | macOS grants Openspot each permission that the spot's own uses need.                          |
| Needs permission | macOS doesn't grant a permission the spot needs yet, or the spot tried a use it didn't name.  |

A spot that needs permission shows a lock on its card. When you press the card, the panel asks you for the permission
it lacks. If the spot tried a use it didn't name, pressing the card opens Settings at the spot.

To take a permission away from one spot, remove the spot. To take it away from every spot, turn it off in System
Settings.

## Let a spot use what it was refused

When a spot lacks a macOS permission, Openspot asks you for it. The request names the spot and each permission it
lacks, with the spot's reason for each. It appears in the panel when you press the spot's card, or in a dialog over
Settings when you click Allow… in Needs Attention. Each permission waits for you to click Allow;
[Let a spot use what it needs](docs/use/change-settings.md#let-a-spot-use-what-it-needs) shows the steps.

A spot that tried a use it didn't name also shows Allow… in Needs Attention. This Allow… allows the use the spot tried,
and records it, as an update with `--yes` does. `openspot spot allow <id> <use>` does the same from Terminal.

- You can allow a use only for a spot that `openspot spot add` added. For a spot you made, add the use to its
  `spot.toml`.
- Only you can allow a use, in Settings or in Terminal. A spot can't allow one for itself.

## The sandbox

Each spot runs in a sandbox, which limits whether it reaches the network and which of your files it reads and writes.

- A spot that lists its sites in `[uses.network]` reaches only those, through Openspot, and the review lists each as
  Sends to its site.
- A spot can't reach the network unless it names the network as a use. Without it, the spot can't look up the address
  of a name either, since a lookup can carry what it read.
- A spot can't run `open` unless it names `network` or `browser`, since `open` of a link sends it. It opens a file, an app
  or a pane of System Settings with [`openspot file open`](docs/reference/commands-keep.md#file-open).
- No spot reaches the clipboard by itself, such as with `pbcopy`. It copies and reads it with
  [`openspot clipboard copy`](docs/reference/commands-work.md#clipboard-copy) and [`clipboard read`](docs/reference/commands-work.md#clipboard-read), which needs the use `clipboard`.
- Each spot has its own temporary folder, as `TMPDIR`. It can't read or write the data or temporary folder of another
  spot.
- No spot reads or writes the vault, even one that lists your home folder in `files`: your keychains, your SSH and GPG
  keys, the folders of wallet apps, such as Electrum, Exodus, Ledger Live, Trezor Suite, Sparrow and Bitcoin Core, and
  the folders of browsers, where wallet extensions such as MetaMask keep their vaults, with your cookies and saved logins.
- A spot reads nothing in your home folder or on another disk but its own folder, its data and temporary folders, the
  folders that its Settings list, a file or folder you pick in its Settings, and the files you give it, such as a drop.
- A spot writes only to its data folder, the temporary folders, the folders that its Settings list, and a file or folder you pick in its Settings. While that list
  holds a folder, the spot can also write to the Trash. A spot that lists your home folder can write anywhere. A spot
  that uses the screen can also write to the Desktop, Movies and the screenshots folder.
- A spot reaches no Bluetooth device unless it names Bluetooth as a use.
- macOS refuses each Apple event that a sandboxed spot sends, so it can't control another app with `osascript`.
- The sandbox stops nothing else. A spot can still read the files of the system and start programs.

> **Important**
> A spot that names full access runs outside the sandbox. Its page in the Store warns you before you install it, and
> names who signed it.

## Signed releases

Each shared spot carries a signed record of its releases. Openspot checks it, so you know who made each version and
that its files are the ones they signed. [The .spot file](docs/reference/spot-file.md) explains what the record holds.

Openspot refuses a `.spot` file whose files don't match its last release. A spot that no one signed installs only
after you confirm it, since nothing shows who made it. A spot can't read anything from the record. The same rules apply
to a spot from the Store, and to one you import from a folder or a GitHub repository, and to `openspot spot add` with a
git URL. A folder you add with `openspot spot add <folder>` installs without that question.

- A version counts on across signers, so a fork of Version 3 is Version 4.
- The review and the Store list every account that signed a release of the spot, the owner first. Each shows its chop,
  its name and the versions it signed. The account that the spot was forked from is marked.
- The account proves who signed. The handle, such as `tony@openspot.sh`, is only the signer's own claim, so two
  accounts can carry the same one. A spot opens and shows its handle with no network.
- A chop shows only when its files match the release. Otherwise, the Store shows a mark made from the account id.
  Adding a spot keeps the chop of each account in it, and never replaces a chop made on this Mac.
- An update installs itself only when the same account signed it and it follows the release you have. A release from
  another account, or one that doesn't follow yours, needs your yes.
- Once you add a spot, it's yours to change. Openspot checks it again only when you add a new version.

Your own account signs what you share; see [Manage your account](docs/use/account.md).
