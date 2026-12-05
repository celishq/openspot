# Trust in Openspot

A spot runs with your rights. This page says what Openspot shows you about a spot before you add it, what it records
after each use, and how the sandbox and signed releases limit what a spot can do.

```toml
title = "Coffee"

[uses]
app = "Quits Openspot when your coffee is done."
```

```sh
#!/bin/sh
openspot app quit
```

Coffee names `app` in its `[uses]`, so its quit of Openspot is a use it declared. Openspot asks you nothing in daily use.
It shows what a spot can do when you add or update it, and shows each use after it happens. A spot gets only the uses
it declares.

## Uses

`[uses]` in a spot's `spot.toml` names what the spot uses, each with why. Openspot doesn't load a spot with an unknown use.

| Use         | The calls that need it                                                                                                                                          |
| ----------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `app`       | `app quit`, `app restart`, each call of `theme` but `theme list`, `update check`, `update install`, `setting set` of `menubar`, `window`, `open`, `float`, `key.<action>` or of the spot `openspot`, and each call of `panel` but `panel state` and `panel wait` |
| `spots`     | `spot add`, `spot remove`, `spot allow`, `spot edit`, `spot prompt`, `spot share`, `spot delete`, `spot new`, `spot run`, `spot log`, `access grant`, `store list`, `store get`, `store update`, `store revert`, `store add`, `store remove`, `store folders`, `setting list`, and `setting get`, `set` or `change` of another spot |
| `screen`    | `screen sources`, `screen shot` and `screen record`                                                                                                             |
| `windows`   | `window frame` and `window move`                                                                                                                                |
| `color`     | `color pick`                                                                                                                                                    |
| `clipboard` | `clipboard copy` and `clipboard read`                                                                                                                           |
| `paste`     | `clipboard paste`                                                                                                                                               |
| `calendar`  | each call of `calendar`                                                                                                                                         |
| `reminders` | each call of `reminders`                                                                                                                                        |
| `power`     | `power lid-closed`                                                                                                                                              |
| `timeline`  | each call of `timeline` but `keep`, `pause` and `resume`, which only you can make; `timeline list` of another spot's timeline needs `read` instead. A spot with it runs on the events of its `[on]` also while the panel is closed. |
| `timer`     | each call of `timer`                                                                                                                                            |
| `attachment` | `attachment add`. A spot with it runs when the panel opens and puts a value in the panel's field. It stays off the panel unless it has a sheet.                                             |
| `read`      | `front app`, `browser tab`, `browser tabs`, `selection read`, `access list` and `access ask`. A read from `show` never asks macOS for access, and fails when Openspot doesn't have it yet.                                             |
| `browser`   | `browser open` and `browser close`. Each asks macOS for the Automation access to the browser, as a read of its tabs does.                                             |
| `network`   | No call. The spot reaches the network. A fetch reads up to 2 MB, or up to the `fetch-limit` of its `spot.toml`, at most 32 MB.                                    |
| `files`     | No call. The spot writes outside its data folder.                                                                                                               |
| `account`   | `account new`, `account sign-out`, `account sync` and `app forget`. Only a spot of `core/openspot.spot` can have it; see [The account](#the-account). |
| `agent`     | No call. The spot and the agent it starts run outside the sandbox, so the agent reaches its own account, the network and your files, and can open a terminal. Only a spot of `core/openspot.spot` can have it: New spot. |

- A call that needs a use the manifest doesn't name fails. Openspot tells you once a day for each spot and use, and the
  spot shows as Needs permission in Settings until you allow the use; see [Let a spot use what it was refused](#let-a-spot-use-what-it-was-refused).
  `openspot check spots` can't report such a call, because only a run shows it. `openspot spot stats` lists each one.
- Openspot knows which spot makes each call of `openspot` by the link it gives each process of the spot on file
  descriptor 11, not from the variables of the process. Each process that the spot starts inherits it, so leave fd 11
  open, and start a command from Swift with `posix_spawn`, since Foundation's `Process` closes it. An app that the spot
  opens doesn't get it, and the link ends with the spot's process. A process of the spot that closed fd 11 is still
  known by the process group that Openspot started it in, but only the link lets it run another spot with
  `openspot run` or tell other spots with `openspot emit`. A call that runs in a process of its own, such as one that
  the running app hands back, runs with the rights of the spot's process and nothing more.
- Each `action=` of a button of a [peek](docs/show/peek.md) is one `openspot` command, which runs in Openspot under the
  uses of the spot whose sheet shows it, and starts no shell. A peek that the Timeline keeps shows the words its spot
  wrote after that spot is gone, and keeps no button that would run the spot.
- Only your own processes can reach the API.
- No other spot and no Terminal reads a secret setting. `setting get` prints `•••` for it, and `setting list` prints
  `set`. `setting set` of it fails. Only its own spot reads it, with `setting get`, and only its row in Settings changes it.
  Openspot keeps a secret in the Keychain, under the spot's id and the setting's key, never in the config, and removes
  it with the spot.

## What macOS gives Openspot

macOS gives each access, such as Screen Recording, to Openspot as a whole. Openspot passes it only to the spots whose
calls need it.

| Access            | The calls that need it                                   | The calls that may need it              |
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

A spot needs an access when a call of one of its own `uses` needs it, such as `paste` Accessibility. An access that a
call only may need is asked for at its first use, and never stops a spot. An action that declares a use of its own, such as
a Paste that declares `paste`, needs its access alone: the spot opens, and only that action shows a lock in its `⌘K`
menu until macOS gives the access. A press of that action asks for the access, and runs nothing.

## Settings › Access

Settings shows which spots can't run yet, and what macOS gives Openspot. You allow an access where you press a spot, so
these pages are a record.

- **Needs you**, at the top of General, where Settings opens, lists each spot that can't run, with one grey line of
  what it lacks and Allow….
- **Privacy** lists each access that a spot needs, the spots that need it, and whether macOS allows it. The accesses
  that no spot needs fold into one row.

A spot is in one of two states:

| State         | Means                                                                                         |
| ------------- | --------------------------------------------------------------------------------------------- |
| Ready         | macOS gives Openspot each access that the spot's own uses need.                               |
| Needs permission | macOS doesn't give Openspot an access that the spot needs yet, or the spot made a call of a use that its `uses` doesn't name. |

A spot that needs your permission shows a lock on its card. A press of the card asks you for the access it lacks, in the panel.
For a use it tried, the press opens Settings at the spot.

To take an access away from one spot of yours, remove the spot. To take it from every spot, turn it off in System Settings.

## Let a spot use what it was refused

A spot that lacks an access of macOS asks you for it in the panel when you press its card, or in an alert on Settings when
you press Allow… in Needs you. The ask
names the spot and each access it lacks, with the spot's reason from its
[`[uses]`](docs/reference/spot-toml.md#descriptions). Allow hides the panel and shows macOS's question or its switch,
and the panel comes back at the next access once you turn one on or answer macOS's question. Each next access waits for your
press of Allow. When the last one is on, a spot with a view opens. Screen Recording
needs Openspot to start again, so its step offers Quit & Reopen, and the ask opens again at the same step. Not Now
or Esc ends it. `openspot access grant <id>` starts the same ask from Terminal.

A spot that tried a use it doesn't name shows Allow… in Needs you too. That Allow… allows the use that the spot tried, and records it in
`spots.lock`, as an update with `--yes` does. `openspot spot allow <id> <use>` does the same from Terminal.

- Only a spot that `openspot spot add` added can be allowed a use. For a spot you made, add the use to `uses` in its
  `spot.toml`.
- Only you can allow a use, in Settings or in Terminal. A spot that you added fails when it calls `openspot spot allow`.

## The review before an add

Before an add, the review shows the title, the `uses`, the accesses of macOS that they need under **Permissions**,
each spot that it binds under **Binds**, and a line **Can also**
with what the code seems to do but doesn't name: the network, `rm`, `screencapture`, `pbcopy` or `pbpaste`, the
microphone or camera, another program it starts, another app it drives with `osascript`, and files in your home folder.
It reads the code, not the readme. A spot that names no use and does none of these shows Uses as No Mac features, and
one that does shows None declared. It warns, and never blocks the add. A bound spot that isn't installed and doesn't come with Openspot shows as not installed.

- The review names each file that Openspot can't show as text, such as the built program of a Swift spot or a built
  view, and says that it can do all that you can. For a built file, it says that the source beside it may not match.
  Openspot can't prove that a built file comes from its source: it only skips one whose name doesn't hold the hash of
  the source that is there now.
- So Openspot runs the program that a Swift spot carries only in three cases: the spot ships inside Openspot, its signed
  release names the program as it is, or the Mac has no Command Line Tools. In the last two, the review has said that the program
  may not match its source. Otherwise, on a Mac with the tools, a spot that you added runs only what Openspot built there
  from the source you can read. A share builds the program and the views first, and its release names them, so a change
  to one after the signing fails the check.
- An install from a store, a drop on My spots, Install on a spot's page or `openspot store get`, shows the same review before it copies the spot's
  folder. In the app, a spot's page shows the review, so its Install copies at once. When the spot changed since the
  page showed it, or its id clashes with one of yours, the review opens again first. A drop or Install on a card opens
  the review, and only its Install copies. `openspot store get` prints the title, the
  uses, Permissions, Binds, Can also, Runs by itself and each file. When the review names any of them but the files, it copies
  nothing until `--yes`.
- After an install in the app, a spot that lacks an access that Permissions named opens its ask in the panel.
- A spot that `store get` installed updates from its own store. While its files are as they came, a newer version
  applies when the Store or `openspot store list` reads the stores, or by `openspot store update`. A spot you edited
  takes no update: `store list` marks it `edited`, and `openspot store revert` moves your copy to the Trash and puts the
  store's version in its place. The review of an update names only what it adds.
- A spot with a `schedule` that reached your spots folder by hand, not by an install, had no review. Before its first
  scheduled run, a message asks you to allow it, and the run waits for your click. Openspot keeps the yes.
- An update that asks for nothing new applies quietly. An update with a new use, binding, Can also or Runs by itself
  waits for `--yes`. So does an update that removes an action that another installed spot binds, or makes an input of one
  required with no default, and the review names each such spot.

## The sandbox

Each process of a spot runs in a sandbox, which holds the network to its `[uses]` and its writes to its `files`.

- A spot reaches no network unless `[uses]` names `network`.
- A spot writes only to its data folder and the temp folders, and to the folders of its `files`, which its Settings
  list, with the Trash while the list holds one. `files = ["~"]` lets it write anywhere. With `screen`, it can also
  write to the Desktop, Movies and the screenshots folder.
- The sandbox stops nothing else. A spot still reads your files, starts programs and sends Apple events.

## Signed releases

A shared spot holds `.openspot/proof.jsonl`: the account events of each person who signed it, and every release,
oldest first. [The .spot file](docs/reference/spot-file.md) says what they hold and how Openspot checks them. Openspot
refuses a `.spot` file that no one signed or whose files don't match its last release. A spot reads nothing from it.
The same holds for a spot of a store, a folder or a GitHub repository, and for `openspot spot add` of a git URL: its
author publishes it with `openspot spot publish`. Only the Openspot store that comes with the app, and a folder that
you add with `openspot spot add <folder>`, need no proof.

- A release names the account that signed it, the handle of its signer and the hash of the signer's chop. Its version
  is its place in the spot's history, whoever signed it, so a fork of Version 3 is Version 4. The review
  and the Store list every account that signed a release of the spot, its owner first, each with its chop, its name and
  the versions it signed, and mark the account the spot was forked from. The account proves who signed. The handle,
  such as `tony@openspot.sh`, is the signer's own word, so two accounts can carry the same one, and a spot opens and
  shows it with no network.
- A chop shows only when its files match the hashes that its release names; otherwise the Store shows the mark made
  from the account id. An add keeps the chop of each account in the spot, and never replaces a chop made on this Mac.
- An update adds itself only when the same account signed it and it follows the release you have. Another account's
  release, or one that does not follow yours, needs your yes.
- Once added, a spot is yours to change. Openspot checks it again only when you add a new version.

## The account

The account signs what you share. Its 12 words give its keys as NIP-06 says, so key 0 opens in another Nostr client.
Its id is the id of its first event, so the same words always give the same account, on any Mac.

- `openspot account show` tells any spot the public facts: whether an account is signed in, its `id`, its `npub`, the `handle`
  it was made with, the day it was made (`since`), whether its words are backed up, and whether it syncs.
- No call prints or takes the 12 words. `account new`, `account sign-out`, `account sync` and `app forget` answer only a spot of
  `core/openspot.spot` that names `account` in its uses. The Account page of Settings shows, checks and takes the words
  inside the app, and it asks for Touch ID or the Mac's password before each act on the key. An unlock counts for 5
  minutes, and only for the act it was asked for. A Mac with neither a password nor Touch ID cannot unlock the key.
- Copy Words puts the shown words on the clipboard marked as concealed, so the Timeline and clipboard managers that
  honour the mark keep no copy, and Universal Clipboard keeps them off your other devices. Openspot clears them after
  1 minute, or when it quits, unless you copied something since.
- The first share makes the key in the panel. The page shows the stamp of the new account with the first six signs of
  its id, asks for a handle, and keeps the key only when you press Create Account and Share and the handle is claimed.
- Sign-in takes only the 12 recovery words. An nsec signs no one in.
- Replace Key in Settings › Account takes your 12 words and moves the account to its next key. Each account event names
  the hash of the next key, so someone who copied your key but not your words cannot replace it. Your id, your handle and
  your spots stay. The new event vouches for the last release of each spot of yours that this Mac knows, and Settings
  says how many. A spot this Mac doesn't know needs one new share.
- Openspot checks each account against the newest chain of its events that this Mac has seen, from your spots, the
  spots you added and `openspot.sh`, not only the one a file carries. So a release that your old key signs after the
  replacement is refused, even in a file whose chain stops before the replacement.
- A handle names its registry, such as `alice@openspot.sh`, and a handle you type without one takes the first registry
  of Settings › Developer › Handle registries, `openspot.sh` by default. Openspot asks a registry about a handle only when
  the registry is in that list, with a NIP-05 request: `https://openspot.sh/.well-known/nostr.json?name=alice`. It
  confirms the handle when the answer names the current key of the signer's account and carries that account's events.
  A confirmed signer reads `@alice`, with `✓ openspot.sh` under it on the stamp, and any other reads `@alice·k3j9ab`,
  with the first six signs of the id. Openspot keeps the last answer, so it works the same when a registry is out of reach.
- While you type a handle, Settings › Account asks the registry whether another account holds it, by its name. Create
  Account claims the handle before it keeps the account: it sends your handle, your account events and a profile that
  your key signs, and `openspot.sh` keeps each handle for the first account that claims it. A handle that another account
  holds keeps no account. When the registry gives no answer, Openspot keeps the account with its handle marked not
  claimed yet, and claims it at each launch until the registry answers. Signing in and changing your handle send
  nothing, but signing in asks each registry of the list for the handle and the newest key of the account, by its id.
- Only a spot of `core/openspot.spot` that names `account` in its uses can reach the key. Openspot removes `account` from the uses of any other spot, and
  `openspot check spots` reports it. The calls of such a spot stay out of the call log and the playground.
