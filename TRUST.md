# Trust in Openspot

A spot runs with your rights, so Openspot shows you what each spot can do before you add it.

Each spot names what it uses, and why. Coffee, for example, quits Openspot when your coffee is done, so it names the
app use with the reason "Quits Openspot when your coffee is done."

Openspot doesn't stop you with questions in daily use. Instead, it shows you what a spot can do when you add or update
it, and blocks each use the spot didn't name. A sandbox limits what the spot can reach, and a signature names who made
each version.

## The review before an add

Before you add a spot, Openspot reads its code and shows you what it can do. It reads the code, not the readme. The
review warns you, but it never blocks the add.

- **Uses** lists what the spot says it uses, such as the clipboard or the network. A spot that names no use and does
  none of the things below shows No Mac features. A spot that names no use but does some of them shows None declared.
- **Permissions** lists the macOS permissions that those uses need.
- **Binds** lists each other spot it can call. A bound spot that isn't installed and doesn't come with Openspot shows
  as not installed.
- **Can also** lists what the code seems to do but doesn't name: the network, `rm`, `screencapture`, `pbcopy` or
  `pbpaste`, the microphone or camera, another program it starts, another app it drives with `osascript`, and files in
  your home folder.
- **Runs by itself** says what the spot runs without you, or Runs only when you use it.

### A file Openspot can't show

The review names each file that Openspot can't show as text, such as the program of a compiled spot or a built view.
It says that such a file can do everything you can. For a built view, it also says that the source beside it may not
match.

A compiled spot runs the program in its folder. Openspot can't prove that the program comes from its source, so a share
includes the source too. Its signed release names the program as it is, so a change to the program after signing fails
the check. A fork builds the program again from its source. A share builds the views first, and its release names them
too.

### An install from a store

An install from a store shows the same review before Openspot copies the spot's folder. That includes a drop on My
spots, Install on a spot's page, and `openspot store get`.

- In the app, a spot's page is the review, so its Install copies at once. If the spot changed since the page showed it,
  the page shows it again and copies nothing.
- A drop, or Install on a card, opens the page over the list, and only the page's Install copies.
- If the spot's id clashes with one of yours, Openspot asks whether to replace yours or keep both.
- `openspot store get` prints the title, the uses, Permissions, Binds, Can also, Runs by itself and each file. If the
  review names any of these but the files, it copies nothing until you add `--yes`.
- After you install a spot in the app, if it lacks a permission listed under Permissions, it opens its request in the
  panel.

### Updates

A spot that `store get` installed updates from its own store. While its files are as they came, a newer version applies
when the Store or `openspot store list` reads the stores, or when you run `openspot store update`.

- The review of an update names only what the update adds.
- An update that asks for nothing new applies quietly.
- An update with a new use, binding, Can also or Runs by itself waits for `--yes`. So does an update that removes an
  action another installed spot binds, or that makes one of its inputs required with no default. The review names each
  such spot.
- A spot you edited takes no update. `store list` marks it `edited`, and `openspot store revert` moves your copy to the
  Trash and puts the store's version in its place.

### A spot that had no review

A spot that runs on a schedule and reached your spots folder by hand, not by an install, had no review. Before its first
scheduled run, a message asks you to allow it, and the run waits for your click. Openspot remembers your yes.

## Uses

Each spot names what it uses, such as the clipboard or the network, with a reason for each. Openspot shows you these
uses when you add the spot, and the spot gets only the uses it names.

When a spot tries a use it didn't name, the call fails. Openspot tells you once a day, and the spot shows Needs
permission in Settings until you allow it; see [Let a spot use what it was refused](#let-a-spot-use-what-it-was-refused).

- Only your own processes can reach Openspot's API.
- A secret setting, such as a token, stays in the Keychain. Only its own spot can read it, and only its row in Settings
  can change it. Openspot removes it when it removes the spot.
- [The commands of each use](docs/reference/spot-toml.md#the-commands-of-each-use) lists exactly what each use allows.

## What macOS gives Openspot

macOS grants each permission, such as Screen Recording, to Openspot as a whole. Openspot passes it on only to the spots
whose calls need it.

| Permission        | The calls that need it                                   | The calls that may need it              |
| ----------------- | -------------------------------------------------------- | --------------------------------------- |
| Accessibility     | `clipboard paste`, `window frame` and `window move`      | `selection read`, for the selected text |
| Automation        | `browser tab` and `browser tabs`                         | `selection read`, for Finder, and `calendar show` |
| Screen Recording  | `screen shot` and `screen record start`                  |                                         |
| Calendars         | `calendar events`, `calendar calendars` and `calendar add` |                                       |
| Reminders         | `reminders due`, `reminders lists`, `reminders add` and `reminders done` |                         |
| Camera            |                                                          | `screen record start` with the camera   |
| Microphone        |                                                          | `screen record start` with the microphone |
| Input Monitoring  |                                                          | `screen record start` that records keys and clicks |
| Keep-awake helper | `power lid-closed`                                       |                                         |

A spot needs a permission when a call of one of its own uses needs it. For example, `paste` needs Accessibility. When a
call only may need a permission, Openspot asks for it at the first use, and it never stops the spot.

An action can name a use of its own, such as a Paste action that names `paste`. Then only that action needs the
permission. The spot still opens, and the action shows a lock in its `⌘K` menu until macOS grants the permission. When
you press the action, it asks for the permission and runs nothing.

## Needs Attention and Privacy

Two pages of Settings show which spots can't run yet, and what macOS grants Openspot. You grant a permission when you
press a spot, so these pages serve as a record.

- **Needs Attention** sits at the top of the sidebar, and shows only when something waits. It lists each spot that
  can't run, with Allow… and one grey line that says what the spot lacks.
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
lacks, with the spot's reason for each. It appears in the panel when you press the spot's card, or in an alert over
Settings when you click Allow… in Needs Attention. Each permission waits for you to click Allow;
[Let a spot use what it needs](docs/use/change-settings.md#let-a-spot-use-what-it-needs) shows the steps.

A spot that tried a use it didn't name also shows Allow… in Needs Attention. This Allow… allows the use the spot tried,
and records it, as an update with `--yes` does. `openspot spot allow <id> <use>` does the same from Terminal.

- You can allow a use only for a spot that `openspot spot add` added. For a spot you made, add the use to its
  `spot.toml`.
- Only you can allow a use, in Settings or in Terminal. If a spot you added calls `openspot spot allow`, the call fails.

## The sandbox

Each spot runs in a sandbox, which limits whether it reaches the network and where it writes.

- A spot can't reach the network unless it names the network as a use.
- A spot writes only to its data folder, the temporary folders, and the folders that its Settings list. While that list
  holds a folder, the spot can also write to the Trash. A spot that lists your home folder can write anywhere. A spot
  that uses the screen can also write to the Desktop, Movies and the screenshots folder.
- macOS refuses each Apple event that a sandboxed spot sends, so it can't control another app with `osascript`.
- The sandbox stops nothing else. A spot can still read your files and start programs.

> **Important**
> A spot that names full access runs outside the sandbox. Its page in the Store warns you before you install it, and
> names who signed it.

## Signed releases

Each shared spot carries a signed record of its releases. Openspot checks it, so you know who made each version and
that its files are the ones they signed. [The .spot file](docs/reference/spot-file.md) explains what the record holds.

Openspot refuses a `.spot` file that no one signed, or whose files don't match its last release. A spot can't read
anything from the record. The same rules apply to a spot from a store, a folder or a GitHub repository, and to
`openspot spot add` with a git URL. Only the Openspot store that comes with the app, and a folder you add with
`openspot spot add <folder>`, need no signature.

- A release names the account that signed it, the signer's handle and the signer's chop. Its version is its place in
  the spot's history, whoever signed it, so a fork of Version 3 is Version 4.
- The review and the Store list every account that signed a release of the spot, the owner first. Each shows its chop,
  its name and the versions it signed. The account that the spot was forked from is marked.
- The account proves who signed. The handle, such as `tony@openspot.sh`, is only the signer's own claim, so two
  accounts can carry the same one. A spot opens and shows its handle with no network.
- A chop shows only when its files match the release. Otherwise, the Store shows a mark made from the account id.
  Adding a spot keeps the chop of each account in it, and never replaces a chop made on this Mac.
- An update installs itself only when the same account signed it and it follows the release you have. A release from
  another account, or one that doesn't follow yours, needs your yes.
- Once you add a spot, it's yours to change. Openspot checks it again only when you add a new version.

## The account

Your account signs what you share. It comes from 12 words, which always give the same account, on any Mac. The words
follow [NIP-06](https://github.com/nostr-protocol/nips/blob/master/06.md), so the account's first key also opens in
another Nostr client.

### Make an account

Your first share makes the account, in the panel. The sheet shows the stamp of the new account, with the first six
characters of its id, and asks for a handle. It keeps the account only when you press Create Account and Share and the
handle is claimed.

- While you type a handle, Openspot asks the registry whether another account holds it.
- Create Account claims the handle before it keeps the account. It sends your handle, your account's public record and
  a profile that your key signs.
- `openspot.sh` keeps each handle for the first account that claims it, so Openspot keeps no account whose handle
  another account holds.
- If the registry doesn't answer, Openspot keeps the account with its handle marked not claimed yet. It tries to claim
  the handle at each launch until the registry answers.

### Keep your words safe

Settings › Account shows, checks and takes the 12 words. It asks for Touch ID or your Mac's password before each act on
the key. An unlock lasts 5 minutes, and only for the act it was asked for. A Mac with neither a password nor Touch ID
can't unlock the key.

- Copy Words puts the words on the clipboard marked as concealed. The Timeline, and clipboard managers that honour the
  mark, keep no copy, and Universal Clipboard keeps them off your other devices.
- Openspot clears the words from the clipboard after 1 minute, or when it quits, unless you've copied something since.
- Sign-in takes only the 12 words. An nsec signs no one in.

### Replace your key

If someone may have copied your key, choose Replace Key in Settings › Account and type your 12 words. Openspot moves
the account to its next key, so someone who copied your key but not your words can't replace it.

- Your id, your handle and your spots stay.
- The new key vouches for the last release of each of your spots that this Mac knows, and Settings says how many. A
  spot this Mac doesn't know needs one new share.
- Openspot then refuses a release that your old key signs after the replacement, even in a file whose record stops
  before it.

### Handles

A handle names its registry, such as `alice@openspot.sh`. A handle you type without one takes the first registry in
Settings › General › Handle registries, `openspot.sh` by default.

- A confirmed signer reads `@alice`, with `✓ openspot.sh` under it on the stamp.
- Any other signer reads `@alice·k3j9ab`, with the first six characters of the account's id.
- Openspot asks a registry about a handle only when the registry is in that list, with a NIP-05 request such as
  `https://openspot.sh/.well-known/nostr.json?name=alice`. It confirms the handle when the answer names the current key
  of the signer's account and carries that account's public record.
- Openspot keeps the last answer, so a handle reads the same when a registry is out of reach.
- Signing in and changing your handle send nothing, but signing in asks each registry in the list for the account's
  handle and newest key, by its id.

### What spots can see

`openspot account show` tells any spot the public facts: whether an account is signed in, its `id`, its `npub`, the
`handle` it was made with, the day it was made (`since`), whether its words are backed up, and whether it syncs.

No call prints or takes the 12 words. Only Openspot's own spots can make, sign out or sync the account, or forget
everything: `account new`, `account sign-out`, `account sync` and `app forget` answer only a spot of
`core/openspot.spot` that names `account` in its uses. Openspot removes `account` from the uses of any other spot, and
`openspot check spots` reports it. The calls of such a spot stay out of the call log and the playground.

[The .spot file](docs/reference/spot-file.md) shows how the account's keys and records work.
