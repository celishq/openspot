# Run your spot on a server

A spot can run on a server, and Openspot draws what the server answers as it draws any spot. The spot on your Mac is one
`spot.toml` whose `main` is the server's address, so no program starts on your Mac.

Cities, in `examples/cities.spot`, shows the time in four cities. Its `cities.js` runs on your Mac and on a server
unchanged:

```toml
main = "https://example.com/spots/cities"
title = "Cities"
icon = "globe"

[on]
"openspot.panel.open" = true
search = true
```

People don't write this file: they [add the spot from your server](../use/remote-spots.md), or run:

```sh
openspot spot add https://example.com/spots/cities --name Cities
```

Openspot reads the `spot.toml` of the server, and writes one with the address in `main`. Its review says Runs on
example.com.

## Answer each word

For each word, Openspot sends one `POST` to the address. Its body holds the word as `arg=`, then the lines that a script
reads on stdin:

```ini
arg=show
input.openspot.route=tokyo
setting.zone=UTC
```

Answer with the lines of the frame, as a script prints them, or with a status other than 200 and a JSON `error`.
[A spot on a server](../reference/protocol.md#a-spot-on-a-server) has every rule. To see each call, with its status and its
time, run `openspot spot log <id>`.

When the server needs a choice, answer with [pages](../show/a-list.md#open-another-list), as Plan a call in Cities does with
a city and an hour. So the spot on the Mac declares no action, and the server alone decides what each word shows.

## Sign each word as you

When your server must know who sends a word, name its host in
[`[uses.network]`](../reference/spot-toml.md#usesnetwork) of its `spot.toml`:

```toml
[uses.network]
"example.com" = { why = "Shows the cities of your account.", authorize = true }
```

Each word then carries an `Authorization: Nostr …` header that the person's account signs. Your server checks it and decides
what the account may do.

## Keep a spot private

A server can keep a spot to the people it gives a role. List a private spot in `GET /spots`, and serve its `spot.toml`, only
to a signed read of an account whose role opens it, and answer 404 to anyone else. People turn on Authorize as you when they
add your server, and [spot browse](../reference/commands-spots.md#spot-browse) says which reads are signed.

## See also

- [The spot server](https://github.com/celishq/openspot/tree/main/server) runs the spots of a team on Cloudflare, with roles, secrets, approvals by a second person, and a web page for people with no Mac.
- [Write it in JavaScript](javascript.md) writes the kind of spot a server runs.
- [`main`](../reference/spot-toml.md#the-program) says which keys mean nothing beside an address.
