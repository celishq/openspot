# Trust in Openspot

A spot runs with your rights. This page explains what Openspot shows you before you add a spot, what it records after
each use, and how the sandbox and signed releases limit what a spot can do.

```toml
title = "Coffee"

[uses]
app = "Quits Openspot when your coffee is done."
```

```sh
#!/bin/sh
openspot app quit
```

Coffee names `app` in its `[uses]`, so quitting Openspot is a use it declared. Openspot doesn't stop you with questions
in daily use. Instead, it shows what a spot can do when you add or update it, and shows each use after it happens.

## Uses

Each spot names what it uses in its `spot.toml`, such as the clipboard or the network, with a reason for each. Openspot
shows you these uses when you add the spot. A spot gets only the uses it names.

If a spot tries a use it didn't name, the call fails. Openspot tells you once a day, and the spot shows Needs permission
in Settings until you allow it. See [Let a spot use what it was refused](#let-a-spot-use-what-it-was-refused).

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

A spot needs a permission when a call of one of its own `uses` needs it. For example, `paste` needs Accessibility. When a
call only may need a permission, Openspot asks for it at the first use, and it never stops the spot.

An action can declare a use of its own, such as a Paste action that declares `paste`. Then only that action needs the
permission. The spot still opens, and the action shows a lock in its `⌘K` menu until macOS grants the permission. Pressing the
action asks for the permission and runs nothing.

## Needs Attention and Privacy

Settings shows which spots can't run yet, and what macOS grants Openspot. You grant a permission when you press a spot, so
these pages serve as a record.

- **Needs You** sits near the top of the list of the Library, after Openspot, and shows only when something waits. It lists each spot that can't run, with Allow… and one
  grey line that says what the spot lacks.
- **Privacy** lists each permission that a spot needs, the spots that need it, and whether macOS allows it. The permissions
  that no spot needs fold into one row.

A spot is in one of two states:

| State         | Means                                                                                         |
| ------------- | --------------------------------------------------------------------------------------------- |
| Ready         | macOS grants Openspot each permission that the spot's own uses need.                              |
| Needs permission | macOS doesn't grant a permission the spot needs yet, or the spot called a use that its `uses` doesn't name. |

A spot that needs permission shows a lock on its card. Pressing the card asks you, in the panel, for the permission it
lacks. If the spot tried a use it didn't name, pressing the card opens Settings at the spot.

To take a permission away from one spot, remove the spot. To take it away from every spot, turn it off in System Settings.

## Let a spot use what it was refused

When a spot lacks a macOS permission, Openspot asks you for it. The request appears in the panel when you press the spot's
card, or in an alert over Settings when you click Allow… in Needs Attention. It names the spot and each permission it lacks, with
the spot's reason from its [`[uses]`](docs/reference/spot-toml.md#descriptions). Each permission waits for you to click
Allow; [Let a spot use what it needs](docs/use/change-settings.md#let-a-spot-use-what-it-needs) shows the steps.

A spot that tried a use it doesn't name also shows Allow… in Needs Attention. This Allow… allows the use the spot tried, and
records it in `spots.lock`, as an update with `--yes` does. `openspot spot allow <id> <use>` does the same from
Terminal.

- You can allow a use only for a spot that `openspot spot add` added. For a spot you made, add the use to `uses` in its
  `spot.toml`.
- Only you can allow a use, in Settings or in Terminal. If a spot you added calls `openspot spot allow`, the call fails.

## The review before an add

Before you add a spot, Openspot shows a review. It lists the spot's title and `uses`, the macOS permissions they need under
**Permissions**, and each spot it binds under **Binds**. Under **Can also**, it lists what the code seems to do but
doesn't name: the network, `rm`, `screencapture`, `pbcopy` or `pbpaste`, the microphone or camera, another program it
starts, another app it drives with `osascript`, and files in your home folder.

The review reads the code, not the readme. A spot that names no use and does none of these shows No Mac features under
Uses. A spot that does some of them shows None declared. The review warns you, but it never blocks the add. A bound spot
that isn't installed and doesn't come with Openspot shows as not installed. A spot's page in the Library says the same facts under What
It Can Do, each as a plain sentence, such as Reads and fills your clipboard or Deletes only its own files.

- The review names each file that Openspot can't show as text, such as the program of a compiled spot or a built view.
  It says that such a file can do everything you can. For a built view, it says that the source beside it may not match.
- A compiled spot runs the program in its folder. Openspot can't prove that the program comes from its source, so a
  share includes the source too. Its signed release names the program as it is, so a change to the program after signing
  fails the check. A fork builds the program again with the spot's `build`. A share builds the views first, and its
  release names them too.
- An install from a store shows the same review before Openspot copies the spot's folder. That includes a drop on My
  spots, Install on a spot's page, and `openspot store get`. In the app, a spot's page is the review, so its Install
  copies at once. If the spot changed since the page showed it, the page shows it again and copies nothing. If its id
  clashes with one of yours, Openspot asks whether to replace yours or keep both. A drop, or Install on a card, opens
  the page over the list, and only the page's Install copies.
- `openspot store get` prints the title, the uses, Permissions, Binds, Can also, Runs by itself and each file. If the
  review names any of these except the files, it copies nothing until you add `--yes`.
- After you install a spot in the app, if it lacks a permission listed under Permissions, it opens its request in the
  panel.
- A spot that `store get` installed updates from its own store. While its files are as they came, a newer version
  applies when the Store or `openspot store list` reads the stores, or when you run `openspot store update`. A spot you
  edited takes no update. `store list` marks it `edited`, and `openspot store revert` moves your copy to the Trash and
  puts the store's version in its place. The review of an update names only what the update adds.
- A spot with a `schedule` that reached your spots folder by hand, not by an install, had no review. Before its first
  scheduled run, a message asks you to allow it, and the run waits for your click. Openspot remembers your yes.
- An update that asks for nothing new applies quietly. An update with a new use, binding, Can also or Runs by itself
  waits for `--yes`. So does an update that removes an action another installed spot binds, or that makes one of its
  inputs required with no default. The review names each such spot.

## The sandbox

Each process of a spot runs in a sandbox. The sandbox limits its network to its `[uses]`, and its writes to its `files`.

- A spot can't reach the network unless its `[uses]` names `network`.
- A spot writes only to its data folder, the temporary folders, and the folders of its `files`, which its Settings list.
  While that list holds a folder, the spot can also write to the Trash. `files = ["~"]` lets it write anywhere. With
  `screen`, it can also write to the Desktop, Movies and the screenshots folder.
- macOS refuses each Apple event that a sandboxed spot sends, so it can't control another app with `osascript`.
- The sandbox stops nothing else. A spot can still read your files and start programs.
- A spot that names `full-access` in its `[uses]` runs outside the sandbox. Its page in the Store warns you before you
  install it, and names who signed it.

## Signed releases

A shared spot holds `.openspot/proof.jsonl`. This file holds the account events of each person who signed the spot, and
every release, oldest first. [The .spot file](docs/reference/spot-file.md) explains what they hold and how Openspot
checks them.

Openspot refuses a `.spot` file that no one signed, or whose files don't match its last release. A spot can't read
anything from the proof. The same rules apply to a spot from a store, a folder or a GitHub repository, and to
`openspot spot add` with a git URL: its author publishes it with `openspot spot publish`. Only the Openspot store that
comes with the app, and a folder you add with `openspot spot add <folder>`, need no proof.

- A release names the account that signed it, the signer's handle and the hash of the signer's chop. Its version is its
  place in the spot's history, whoever signed it, so a fork of Version 3 is Version 4.
- The review and the Store list every account that signed a release of the spot, the owner first. Each shows its chop,
  its name and the versions it signed. The account that the spot was forked from is marked.
- The account proves who signed. The handle, such as `tony@openspot.sh`, is only the signer's own claim, so two accounts
  can carry the same one. A spot opens and shows its handle with no network.
- A chop shows only when its files match the hashes its release names. Otherwise, the Store shows a mark made from the
  account id. Adding a spot keeps the chop of each account in it, and never replaces a chop made on this Mac.
- An update installs itself only when the same account signed it and it follows the release you have. A release from
  another account, or one that doesn't follow yours, needs your yes.
- Once you add a spot, it's yours to change. Openspot checks it again only when you add a new version.

## The account

Your account signs what you share. Its 12 words give its keys as NIP-06 defines, so key 0 opens in another Nostr client.
Its id is the id of its first event, so the same words always give the same account, on any Mac.

- `openspot account show` tells any spot the public facts: whether an account is signed in, its `id`, its `npub`, the
  `handle` it was made with, the day it was made (`since`), whether its words are backed up, and whether it syncs.
- No call prints or takes the 12 words. `account new`, `account sign-out`, `account sync` and `app forget` answer only a
  spot of `core/openspot.spot` that names `account` in its uses.
- The Account page of Settings shows, checks and takes the words inside the app. It asks for Touch ID or your Mac's
  password before each act on the key. An unlock lasts 5 minutes, and only for the act it was asked for. A Mac with
  neither a password nor Touch ID can't unlock the key.
- Copy Words puts the words on the clipboard marked as concealed. The Timeline, and clipboard managers that honour the
  mark, keep no copy, and Universal Clipboard keeps them off your other devices. Openspot clears them after 1 minute, or
  when it quits, unless you've copied something since.
- Your first share makes the key, in the panel. The sheet shows the stamp of the new account with the first six
  characters of its id, and asks for a handle. It keeps the key only when you press Create Account and Share and the
  handle is claimed.
- Sign-in takes only the 12 recovery words. An nsec signs no one in.
- Replace Key in Settings › Account takes your 12 words and moves the account to its next key. Each account event names
  the hash of the next key, so someone who copied your key but not your words can't replace it. Your id, your handle and
  your spots stay. The new event vouches for the last release of each of your spots that this Mac knows, and Settings
  says how many. A spot this Mac doesn't know needs one new share.
- Openspot checks each account against the newest chain of its events that this Mac has seen, not only the chain a file
  carries. It finds them in your spots, the spots you added and `openspot.sh`. So it refuses a release that your old key
  signs after the replacement, even in a file whose chain stops before the replacement.
- A handle names its registry, such as `alice@openspot.sh`. A handle you type without one takes the first registry in
  Settings › General › Handle registries, `openspot.sh` by default. Openspot asks a registry about a handle only when
  the registry is in that list, with a NIP-05 request: `https://openspot.sh/.well-known/nostr.json?name=alice`. It
  confirms the handle when the answer names the current key of the signer's account and carries that account's events.
- A confirmed signer reads `@alice`, with `✓ openspot.sh` under it on the stamp. Any other signer reads `@alice·k3j9ab`,
  with the first six characters of the id. Openspot keeps the last answer, so it works the same when a registry is out
  of reach.
- While you type a handle, Settings › Account asks the registry, by name, whether another account holds it. Create
  Account claims the handle before it keeps the account. It sends your handle, your account events and a profile that
  your key signs. `openspot.sh` keeps each handle for the first account that claims it, so Openspot keeps no account
  whose handle another account holds.
- If the registry doesn't answer, Openspot keeps the account with its handle marked not claimed yet, and tries to claim
  it at each launch until the registry answers. Signing in and changing your handle send nothing, but signing in asks
  each registry in the list for the account's handle and newest key, by its id.
- Only a spot of `core/openspot.spot` that names `account` in its uses can reach the key. Openspot removes `account`
  from the uses of any other spot, and `openspot check spots` reports it. The calls of such a spot stay out of the call
  log and the playground.
