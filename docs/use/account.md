# Manage your account

Your account signs what you share. It comes from 12 words, which always give the same account, on any Mac.

## Make an account

You don't need an account until you share a spot. Your first share makes the account, in the panel. The sheet shows the
stamp of the new account and asks for a handle, such as `alice`. To keep the account, press Create Account and Share.

- While you type, Openspot tells you whether another account already holds the handle.
- If the handle registry doesn't answer, Openspot keeps your account and claims the handle at a later launch.

## Keep your words safe

With the 12 words, you can sign in to your account on any Mac. So can anyone else who has them.

Settings › Account shows, checks and takes the 12 words. It asks for Touch ID or your Mac's password before each act on
the key. An unlock lasts 5 minutes, and only for the act it was asked for. A Mac with neither a password nor Touch ID
can't unlock the key.

- Copy Words puts the words on the clipboard marked as concealed. The Timeline, and clipboard managers that honour the
  mark, keep no copy, and Universal Clipboard keeps them off your other devices.
- Openspot clears the words from the clipboard after 1 minute, or when it quits, unless you've copied something since.
- Sign-in takes only the 12 words. An nsec signs no one in.

## Replace your key

If someone may have copied your key, choose Replace Key in Settings › Account and type your 12 words. Your id, your
handle and your spots stay. Someone who copied your key but not your words can't replace it, and Openspot refuses what
the old key signs after the replacement. Settings says how many of your spots the new key stands by. A spot this Mac
doesn't know needs one new share.

## Handles

Your handle names you on the stamp of each spot you share. Under it are your short public key and the month your account
started, as in Settings › Account. A confirmed handle has `✓ openspot.sh` beside it. Elsewhere, a handle that isn't
confirmed reads `@alice·k3j9ab`, with the first six characters of the account's id.

To use another registry than `openspot.sh`, add it in Settings › Developer › Handle registries.

## Change your chop

Your chop is the picture on your stamp. To change it, choose Edit Your Chop in Settings › Account. Choose or drop a file
for each layer, and set how the relief and the finish look. The next time you share a spot, it carries the new chop.

## What spots can see

Any spot can read the public facts of your account, such as its id and handle, with
[`openspot account show`](../reference/commands-panel.md#account-show). No spot but Openspot's own can see your 12 words
or change your account; see [`account`](../reference/spot-toml.md#account).

To give someone your account ID, choose Copy Account ID in the menu of Settings › Account. It stays the same when you
replace your key or change your handle.

[Handles and registries](../reference/spot-file.md#handles-and-registries) and [Proof records](../reference/spot-file.md#proof-records)
show how the account's keys, records and handles work.
