# Manage your account

Your account signs what you share. It comes from 12 words, which always give the same account, on any Mac. The words
follow [NIP-06](https://github.com/nostr-protocol/nips/blob/master/06.md), so the account's first key also opens in
another Nostr client.

## Make an account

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

## Keep your words safe

Settings › Account shows, checks and takes the 12 words. It asks for Touch ID or your Mac's password before each act on
the key. An unlock lasts 5 minutes, and only for the act it was asked for. A Mac with neither a password nor Touch ID
can't unlock the key.

- Copy Words puts the words on the clipboard marked as concealed. The Timeline, and clipboard managers that honour the
  mark, keep no copy, and Universal Clipboard keeps them off your other devices.
- Openspot clears the words from the clipboard after 1 minute, or when it quits, unless you've copied something since.
- Sign-in takes only the 12 words. An nsec signs no one in.

## Replace your key

If someone may have copied your key, choose Replace Key in Settings › Account and type your 12 words. Openspot moves
the account to its next key, so someone who copied your key but not your words can't replace it.

- Your id, your handle and your spots stay.
- The new key vouches for the last release of each of your spots that this Mac knows, and Settings says how many. A
  spot this Mac doesn't know needs one new share.
- Openspot then refuses a release that your old key signs after the replacement, even in a file whose record stops
  before it.

## Handles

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

## What spots can see

`openspot account show` tells any spot the public facts: whether an account is signed in, its `id`, its `npub`, the
`handle` it was made with, the day it was made (`since`), whether its words are backed up, and whether it syncs.

No spot but Openspot's own can see your 12 words or change your account; see
[`account`](../reference/spot-toml.md#account).

[The .spot file](../reference/spot-file.md) shows how the account's keys and records work.
