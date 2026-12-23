# Run your spot on a server

A spot can run on a spot server, and Openspot draws what the server answers as it draws any spot. The spot on your Mac is
one `spot.toml` whose `main` is the server's address. It holds no program, so nothing starts on your Mac.

The examples on this page use Cities, a spot that shows the time in four cities, on a server at `example.com`. Its `cities.js`, in
`examples/cities.spot`, runs on your Mac and on a server unchanged.

## Point main at the server

Use this when the server runs your spot. Copy its `spot.toml`, and put the address of the spot on the server in
`main`:

```toml
main = "https://example.com/spots/cities"
title = "Cities"
icon = "globe"

[on]
"openspot.panel.open" = true
search = true
```

`main` takes an `https` address of any host, or `http` on `localhost`. The spot uses `network` without naming it in
[`[uses]`](../reference/spot-toml.md#uses).

Before you add the spot, its review says Runs on example.com, so you know where each word goes.

## Add a remote spot

A remote spot is a spot of yours that runs on a server, at `<server>/spots/<id>`. To add one:

1. Open Remote spots, choose Add a server…, type the server's address, such as `localhost:8792` or `example.com`, and
   press `⌘` Return. Remote spots opens the server's spots, or says why it can't reach the server.
2. Choose a spot to see where it runs and your remote spots of it. Give the new one a name, and fill in its settings
   when it has some.
3. Press Create. Your remote spot's card shows first on your panel.

Remote spots keeps each server that answers. Its first page lists them, with how many spots each runs, and a server's
page shows how many remote spots you added of each spot.

To remove a server, select it and press `⌘⌫`. Once the time to undo ends, Remote spots removes it with each of your
remote spots on it.

You can add several remote spots of one spot on a server, each with its own name, settings and card. Each sends its words to the same
spot, with its own settings.

From Terminal, `openspot spot browse <server>` lists the spots, and `openspot spot add <address> --name <name>` adds
a remote spot of one; see [spot add](../reference/commands-spots.md#spot-add). Openspot writes the spot's `spot.toml` for you, with its address
in `main`.

## Keep a spot private

A server can keep a spot to the people it gives a role. It lists a private spot in `GET /spots`, and serves its
`spot.toml`, only to a read signed by an account whose role opens the spot. To anyone else, it lists only its public spots
and answers 404 for the private `spot.toml`.

Openspot signs a read of a server as you, with an `Authorization: Nostr …` header for the address and the method it reads,
only to a server that you added authorized as you, or that a spot's [`[uses.network]`](../reference/spot-toml.md#usesnetwork) gives `authorize = true`:

- A read of a server that you added with Authorize as you in Remote spots, or with
  [`openspot server add --authorize`](../reference/commands-spots.md#server-add), is signed, whoever reads it.
- A spot's read, such as `openspot spot browse`, signs only to a host of its own `[uses.network]` with `authorize = true`.
- A read from Terminal signs only to a host that one of your spots names with `authorize = true`.
- An update of a remote spot signs only when its own `[uses.network]` gives its server `authorize = true`. A restore of one reads it as anyone.

A server that knows your account then shows you the spots it keeps for you. Any other read, and any read with no account
on your Mac, goes as anyone, and sees the public spots.

## Know what each word sends

For each word, Openspot sends one `POST` to the address. Its body holds the lines that a script reads on stdin, after
the word as `arg=`:

```ini
arg=show
input.openspot.route=tokyo
setting.zone=UTC
```

The server answers with the lines of the frame, as a script prints them. A [secret](../remember/settings.md#keep-a-secret)
setting stays on your Mac.

When the server needs a choice, it can answer with pages, as Plan a call in Cities does with a city and an hour; see
[Open another list](../show/a-list.md#open-another-list). So the spot on your Mac declares no action, and the server alone
decides what each word shows.

When the server answers anything but 200, the card shows the `error` of its JSON answer, such as
`{ "error": "This server has no spot cities." }`. When the server can't be reached, the card says so, and the next word
tries again.

To see each call, run `openspot spot log <id>`. A call to a server shows the address, the status and the time the server
took, such as `POST https://example.com/spots/cities · 200 · 0.11 s`.

A spot on a server answers the search once typing pauses, as a script does; see
[How often search comes](../reference/protocol.md#how-often-search-comes).

## Sign each word as you

When the server must know who sends a word, name its host in [`[uses.network]`](../reference/spot-toml.md#usesnetwork):

```toml
[uses.network]
"example.com" = { why = "Shows the cities of your account.", authorize = true }
```

Each word then carries an `Authorization: Nostr …` header that your account signs, as `env.fetch` does with
`authorize: true`. The server decides what your account may do, and when it refuses, the card shows the `error` of its
answer. With no account on your Mac, the card says so, and Openspot sends nothing. A remote spot that doesn't give
its server `authorize = true` sends no signature.

`spot add` keeps the `[uses.network]` of the server's `spot.toml`, so its review says that the spot authorizes as you.

## Leave out what only your Mac can run

The server runs the program, so `views`, `build`, `test`, `stay`, `files` and `[bindings]` mean nothing beside an
address. Openspot leaves each of them out, and `openspot check` names each one, so you can remove it.

## See also

- [Write it in JavaScript](javascript.md) writes the kind of spot a server runs.
- [`main`](../reference/spot-toml.md#main) says what each kind of program is.
