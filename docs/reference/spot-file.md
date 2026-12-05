# The .spot file

A `.spot` is a spot that proves who made it and every version before, with no network. It is a folder, or the same
folder zipped with its files at the top. It holds one spot, and installs into a folder named after its spot id, the
[`id`](spot-toml.md#keys) of its `spot.toml`. `openspot spot verify` checks one:

```text
openspot spot verify ~/Downloads/Cups.spot
```

## The layout

```text
Cups.spot
  spot.toml              the spot's files, as its last release lists them
  cups.sh
  .openspot/
    proof.jsonl          account records and releases, oldest first
    blobs/<b3 hash>      each older version of a file and each chop file, once; it can be left out
```

Openspot reads the files outside `.openspot/`. They include the program that the spot's
[`build`](spot-toml.md#the-program) made and the `.view` file of each view, so the release names them as any other file,
and the spot runs on a Mac with no developer tools. A program is a universal binary, for Apple and Intel. The files also
hold the source of the program and of each view. Openspot clears the quarantine of each program of a `.spot` it
installs.

## Proof records

Each line of `proof.jsonl` is one Nostr record, which
[NIP-01](https://github.com/nostr-protocol/nips/blob/master/01.md) calls an event. Its `id` is the sha256 of
`[0, pubkey, created_at, kind, tags, content]`, and `sig` is a Schnorr signature of the `id` over secp256k1.
A file hash is BLAKE3, written `b3:<64 hex>`.

### Account record, kind 3060

| Tag                        | Is                                                                   |
| -------------------------- | -------------------------------------------------------------------- |
| `["next", <hex>]`          | The sha256 of the next key's 32-byte public key. Required.           |
| `["o", <account id>]`      | The account. Every record but the first has it.                      |
| `["e", <id>, "", "prev"]`  | The account record before it. Every record but the first has it.    |
| `["vouch", <release id>]`  | A release that an older key signed and the new key still stands by. |

The account id is the `id` of the first account record, and it never changes. Each later record is signed by the key
that the record before it named in `next`, so only the holder of the next key can replace a key. Key n is account n
of [NIP-06](https://github.com/nostr-protocol/nips/blob/master/06.md), from the account's 12 words.

Replace Key adds a record with one `vouch` for the last release of each spot of the account that the Mac knows. The first
record, and a later one with no `vouch`, are the same for the same words on any Mac.

### Release, kind 30063

| Tag                                            | Is                                                     |
| ---------------------------------------------- | ------------------------------------------------------ |
| `["d", "<spot id>@<version>"]`                 | Required.                                              |
| `["i", <spot id>]`                             | The `id` of `spot.toml`. Required.                     |
| `["version", <n>]`                             | Its place in the chain: the first release is 1.        |
| `["o", <account id>]`                          | The account that signed it. Required.                  |
| `["handle", <handle>]`                         | The handle of the account when it signed, such as `tony@openspot.sh`. |
| `["e", <id>, "", "parent"]`                    | The release before it. Every release but the first.    |
| `["chop", "b3:<hex>"]`                         | The hash of the signer's `chop.json`.                  |
| `["file", <path>, "b3:<hex>", <size>, <mode>]` | One for each file, with the mode `755` or `644`.       |

The content is the spot's `readme.md`.

### The chop

`chop.json` maps each file of the signer's chop to its hash, and it and each file it names lie in `.openspot/blobs/`:

```json
{"chop.toml":"b3:…","shape.svg":"b3:…"}
```

It names any of `chop.toml`, `shape.svg`, `body.png`, `normal.png`, `relief.png`, `relief.svg` and `finish.png`. A chop
over 512 KB travels as `chop.toml` alone. Openspot shows a chop only when its blobs match the hashes that its release
names; otherwise it shows the mark made from the account id.

## The check

1. Each record matches its `id` and its signature.
2. Each account's records follow each other by `prev`, and each is signed by the key that the one before named.
3. Each release follows the one before it by `parent`, names the same spot id and the next version, and is signed by a
   key of its account. A fork goes on counting: a fork of Version 3 is Version 4.
   A release by a key that its account has replaced counts only when a later release of the same account is signed by a
   newer key, or a later account record vouches for it or for a later release of the same account.
4. Each account is checked against the newest chain of its records that this Mac knows: from the spots you added, the
   spots you signed, and `openspot.sh`. A longer chain that follows the known one replaces it in `accounts/<id>/chain.jsonl`.
   Of two chains that part after the same record, the one this Mac saw first stays, and a file that holds the other fails.
5. The files are the ones that the last release names, with none missing or added.

The account of the last release owns the spot: a spot is its account and its spot id together. When an earlier
release is by another account, the spot is a fork of that release.

The tests of the app check these rules against the proof in `app/Tests/Vectors/proof.jsonl`: an account that replaced
its key, then a fork by a second account.
