# The .spot file

A `.spot` is one spot that proves, with no network, who made it and each version before it.
[Share your spot](../further/share.md) makes one.

A `.spot` file holds this folder:

```text
Cups.spot
  spot.toml              the spot's files, as its last release lists them
  cups.sh
  .openspot/
    proof.jsonl          account records and releases, oldest first
    blobs/<sha256 hex>   each older version of a file and each chop file, once; it can be left out
```

To check one, run `openspot spot verify`:

```sh
openspot spot verify ~/Downloads/Cups.spot
```

The file has these parts:

| Part                                   | Holds                                         |
| -------------------------------------- | --------------------------------------------- |
| [The layout](#the-layout)              | The files of the spot and of its proof.       |
| [Proof records](#proof-records)        | The account records and the releases.         |
| [The chop](#the-chop)                  | The signer's chop and its files.              |
| [The check](#the-check)                | What Openspot checks before it trusts a file. |
| [Who owns the spot](#who-owns-the-spot) | The owner, its authors and a fork.           |
| [What a share writes](#what-a-share-writes) | The release and the next version.        |

## The layout

A `.spot` is a folder, or that folder zipped with its files at the top.

- A `.zip` that holds one spot opens as a `.spot`. A zip of several spots is refused.
- It installs into a folder named after the [`id`](spot-toml.md#id) of its `spot.toml`.
- Openspot reads the files outside `.openspot/`.
- They hold the program that [`build`](spot-toml.md#the-program) made, as a universal binary, and the `.view` file of
  each view, so the spot runs on a Mac with no developer tools.
- They also hold the source of the program and of each view.
- When Openspot installs a `.spot`, it clears the quarantine of each program.

## Proof records

Each line of `proof.jsonl` is one Nostr record, which [NIP-01](https://github.com/nostr-protocol/nips/blob/master/01.md)
calls an event.

- Its `id` is the sha256 of `[0, pubkey, created_at, kind, tags, content]`.
- Its `sig` is a Schnorr signature of the `id` over secp256k1.
- A file hash is sha256, written `sha256:<64 lowercase hex>`. A blob in `.openspot/blobs/` is named by its hex alone.

### Account record, kind 3060

| Tag                        | Is                                                                   |
| -------------------------- | -------------------------------------------------------------------- |
| `["next", <hex>]`          | The sha256 of the next key's 32-byte public key. Required.           |
| `["o", <account id>]`      | The account. Every record but the first has it.                      |
| `["e", <id>, "", "prev"]`  | The account record before it. Every record but the first has it.    |
| `["vouch", <release id>]`  | A release that an older key signed and the new key still stands by. |

- The account id is the `id` of the first account record, and it never changes.
- Each later record is signed by the key that the one before named in `next`, so only the holder of the next key can
  replace a key.

#### Keys and their replacement

- Key n is account n of [NIP-06](https://github.com/nostr-protocol/nips/blob/master/06.md), from the account's 12 words.
- Replace Key adds a record with a `vouch` for the last release of each of the account's spots that the Mac knows.
- After a replacement, Openspot refuses a release that the old key signs, even in a file whose record stops before
  the replacement.
- The first record, and any later one with no `vouch`, come out the same on any Mac from the same words.

### Release, kind 30063

| Tag                                                | Is                                                                    |
| -------------------------------------------------- | --------------------------------------------------------------------- |
| `["d", "<spot id>@<version>"]`                     | Required.                                                             |
| `["i", <spot id>]`                                 | The `id` of `spot.toml`. Required.                                    |
| `["version", <n>]`                                 | Its place in the chain: the first release is 1.                       |
| `["o", <account id>]`                              | The account that signed it. Required.                                 |
| `["handle", <handle>]`                             | The handle of the account when it signed, such as `tony@openspot.sh`. |
| `["e", <id>, "", "parent"]`                        | The release before it. Every release but the first.                   |
| `["chop", "sha256:<hex>"]`                         | The hash of the signer's `chop.json`.                                 |
| `["author", <account id>]`                         | One for each account in [`[authors]`](spot-toml.md#authors).          |
| `["file", <path>, "sha256:<hex>", <size>, <mode>]` | One for each file, with the mode `755` or `644`.                      |

The content is the spot's `readme.md`.

## Handles and registries

A handle names its registry, such as `alice@openspot.sh`. A handle typed without one takes the first registry in
Settings › Developer › Handle registries, `openspot.sh` by default.

- Create Account claims the handle before it keeps the account. It sends the handle, the account's public record and a
  profile that its key signs.
- `openspot.sh` keeps each handle for the first account that claims it, so Openspot keeps no account whose handle
  another account holds.
- If the registry doesn't answer, Openspot keeps the account with its handle marked not claimed yet, and tries to claim
  it at each launch until the registry answers.
- The 12 words follow [NIP-06](https://github.com/nostr-protocol/nips/blob/master/06.md), so the account's first key
  also opens in another Nostr client.

#### How Openspot asks a registry

- Openspot asks a registry about a handle only when the registry is in that list, with a NIP-05 request such as
  `https://openspot.sh/.well-known/nostr.json?name=alice`. It confirms the handle when the answer names the current key
  of the signer's account and carries that account's public record.
- Openspot keeps the last answer, so a handle reads the same when a registry is out of reach.
- Signing in takes only the 12 words, not an nsec.
- A handle that isn't confirmed shows the first six characters of the account's id, such as `@alice·k3j9ab`.
- Signing in and changing a handle send nothing, but signing in asks each registry in the list for the account's handle
  and newest key, by its id.

## The chop

`chop.json` maps each file of the signer's chop to its hash. It and each file it names are in `.openspot/blobs/`:

```json
{"chop.toml":"sha256:…","shape.svg":"sha256:…"}
```

- It names any of `chop.toml`, `shape.svg`, `body.png`, `normal.png`, `relief.png`, `relief.svg` and `finish.png`.
- Each file is at most 125 KB. Openspot makes a larger picture smaller, and leaves out any other larger file.
- Openspot shows a chop only when its blobs match the hashes its release names. Otherwise, it shows the mark made from
  the account id.
- Adding a spot keeps the chop of each account in it, and never replaces a chop made on this Mac.

## The check

1. Each record matches its `id` and its signature.
2. Each account's records follow each other by `prev`, and each is signed by the key that the one before named.
3. Each release follows the one before by `parent`, names the same spot id and the next version, and is signed by a key
   of its account.
4. Each account is checked against the newest chain of its records that this Mac knows.
5. The files are the ones that the last release names, with none missing or added.

#### Forks, replaced keys and the chains this Mac knows

- A fork goes on counting: a fork of Version 3 is Version 4.
- A release by a replaced key counts only when a later release of its account is signed by a newer key, or a later
  account record vouches for it or for a later release of that account.
- The chains this Mac knows come from the spots you added, the spots you signed, and `openspot.sh`.
- A longer chain that follows the known one replaces it in `accounts/<id>/chain.jsonl`.
- Of two chains that part after the same record, the one this Mac saw first stays, and a file that holds the other
  fails.
- The app's tests check these rules against `app/Tests/Vectors/proof.jsonl`: an account that replaced its key, then a
  fork by a second account.

## Who owns the spot

- The account of the first release owns the spot: a spot is its owner's account and its spot id together.
- The owner stays while the owner, or an author in the newest list the owner signed, signs the next release. So an
  author's version is an update of the owner's spot.
- A release by any other account is a fork, and that account owns the fork. The fork keeps the `[authors]` of its
  `spot.toml`, so check them before you share it.
- The list in an author's release doesn't count, so an author can't add or remove an author.
- Only the owner can remove the spot from the Store.
- The Store refuses an author's version that doesn't follow its newest approved version. That stops an author the owner
  has removed.
- The app's tests check these rules against `app/Tests/Vectors/authors.jsonl`.

## What a share writes

- Openspot keeps the release. The first share writes an [`id`](spot-toml.md#id) into the spot's `spot.toml`, and
  nothing else.
- A share of changed files adds the next version to the history of the copy you have, so a fork keeps its maker.
- A fork of a spot you also share keeps its history in its own `.openspot` folder, apart from yours.
- A copy that Keep Both gave a new id is shared under the id that its maker signed.
- A share with no change copies the file with its signer's stamp, and asks for no account and no Touch ID. When you
  signed it and your chop changed since, the share adds the next version.
- The file holds every earlier version, so it proves who made each one. The spot itself can't read the proof.
- An install from the Store or an import needs the proof. A spot copied into a folder by hand doesn't install from it.
