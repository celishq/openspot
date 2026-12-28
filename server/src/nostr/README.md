# nostr

The nostr code of the server, which the package gives as `openspot-server/nostr/<file>`: the NIP-01 event and its signature, keys, filters,
signed HTTP requests (NIP-98), [NIP-59](https://github.com/nostr-protocol/nips/blob/master/59.md) gifts, a relay in a Durable Object and a
connection to one. It also holds the 3060 chain of an Openspot account, and `Refusal`, why a call or a record is refused.

`gifts.jsonl` of its tests holds two gifts that a server made and two that the app made, which each side must open. `nip44.vectors.json` holds
the published cases of [NIP-44](https://github.com/nostr-protocol/nips/blob/master/44.md).
