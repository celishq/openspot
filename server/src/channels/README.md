# Channels

A channel takes any text from any server, script or service, and gives it to one Mac. It is a pair of keys: the public one is its
address, and the Mac keeps the secret one. The [web door](web-door.ts) wraps each text for that key as a
[NIP-59](https://github.com/nostr-protocol/nips/blob/master/59.md) gift, locked by NIP-44, and keeps, reads and logs none of it. The
[`Inbox`](inbox.ts) of the channel, a Durable Object with SQLite of its own, holds the gift until the Mac takes it. So
the server sees a text only for the moment in which the door wraps it, and the inbox knows when a message came, how large it is, a
key made for that one message, and how it ended.

Turn the invocation logs of the server's Worker off, since they hold each URL, and that of a channel names its address and a receipt.

## Send

```sh norun
curl -d 'Backup done' https://api.openspot.sh/channels/$ADDRESS
```

| Call | Does | Answer |
|---|---|---|
| `POST /channels/<address>` | sends the body, a text of up to 256 KB | `receipt=<receipt>` |
| `POST /channels/<address>?wait` | sends it and waits for an answer; `?wait=10m` waits no longer than that, and `?wait` a day, or as long as the channel keeps a message when that is more; 7 days at most | the answer, or 202 with `receipt=<receipt>` and `status=pending` |
| `GET /channels/<address>/<receipt>` | waits for the answer again | the same |
| `PUT /channels/<address>/<receipt>` | puts another text in place of the one it sent, and takes `?wait` too; without it, a sender who waits still waits until the same time | as `POST` |
| `DELETE /channels/<address>/<receipt>` | takes the message back; each call that waits gets `status=closed` | empty |

- **The receipt** is the secret key that sealed the message, in the form of an address. The answer is a gift to it, so only its holder reads
  the answer, as often as it asks in the hour after it. The inbox keeps only its public key.
- **A call that waits** is held up to 55 seconds (`HOLD`), so no call outlives a deploy, a sleeping laptop or an idle proxy. The sender
  then repeats the `GET`. An answer is the text that the spot on the Mac gave. With no answer in time it is `status=timeout`.
- **JSON:** with `Accept: application/json`, the lines of `key=value` of an answer are an object.
- **An address** is 32 bytes in [z-base-32](https://philzimmermann.com/docs/human-oriented-base-32-encoding.txt), 52 lowercase letters and
  digits.

A refusal is JSON, `{ "error": "<why>" }`:

| Status | When |
|---|---|
| 400 | an empty text, or a `wait` that is no time |
| 404 | no channel has the address, or no message the receipt |
| 409 | a change of a message that ended; `reason` is `answered`, `removed` or `timeout` |
| 413 | a text over 256 KB, or too large once it is locked |
| 429 | past 30 messages a minute in one channel (the rate limit `SENDS`), or 50 wait for the Mac already |

## Read

The Mac opens a websocket to `/channels/<address>` and speaks NIP-01 there, as to a relay. It signs in by NIP-42 as the key of the
channel; any other key is refused. Then it sends:

- **A card,** kind 30078 with `d` = `openspot.channel` and `keep`, the seconds that a message waits, 60 to 604800. The first one makes the
  channel, and at most 5 a minute come from one IP. An address with no card stores nothing.
- **`REQ`** for kind 1059, which gives the gifts that wait and then each new one. A message with a `wait` tag has a sender who
  waits until that time. A gift from the same key as an earlier one is a change of it, and one that holds a kind 5 takes it back.
- **A deletion,** kind 5 with the `e` of each gift it took, and the inbox drops the gift. One that no Mac takes goes at its `expiration`, while its sender
  may still wait.
- **An answer,** a gift to the key that sealed the message, with the `e` of the gift it answers. The first answer wins. Another gets
  `blocked:` with `answered`, `changed`, `gone`, `removed` or `timeout`. The same answer again gets `OK`, since its Mac may not know that it arrived.
- **A request to vanish,** kind 62 (NIP-62), which removes the channel with all it holds.
