---
draft: true
---

# Run a spot server for your team

A spot server runs spots for the people you name. They use them on the panel, or in a browser when they have no Mac. Your
first one runs Hello, which greets whoever opens it.

The server runs on [Cloudflare Workers](https://developers.cloudflare.com/workers/), so you need a Cloudflare account, and
[Node.js](https://nodejs.org) 22.18 or later. It also runs [on your own machine](your-own-machine.md).

## Make the folder

A server is a folder. Hello needs four files:

```text
team-spots/
  server.toml
  wrangler.toml
  spots/
    hello.spot/
      spot.toml
      hello.js
```

Make the folder, and install the server in it:

```sh norun
mkdir -p team-spots/spots/hello.spot
cd team-spots
npm init -y
npm install openspot-server wrangler
```

`server.toml` says who may run what. For now, anyone can run Hello:

```toml
[roles.anyone]
can = ["hello"]
```

## Write the spot

A spot on a server is a spot [in JavaScript](../further/javascript.md), with a `spot.toml` like any other.

`spots/hello.spot/spot.toml`:

```toml
main = "hello.js"
title = "Hello"
icon = "bubble.left"
```

`spots/hello.spot/hello.js`:

```js norun
export default {
  show(input, env) {
    return [{ item: "hello", title: `Hello ${env.caller.name ?? "stranger"}` }]
  },
}
```

## Try it

`wrangler.toml` tells Cloudflare how to build and run the server. Write it with this command:

```sh norun
npx openspot-server wrangler
```

It names the server after your folder, and you can change the `name`. When a new spot needs more from Cloudflare, such as a clock,
`wrangler dev` and `wrangler deploy` stop and ask you to run the command again. It only adds lines, and never changes yours.

Then start the server on your Mac:

```sh norun
npx wrangler dev
```

Open `http://localhost:8787` in a browser, and press Hello. It says Hello stranger, since it doesn't know you yet.

## Put it online

```sh norun
npx wrangler deploy
```

The first time, Cloudflare asks you to sign in. The command then prints the address of your server, such as
`https://team-spots.example.workers.dev`.

Choose the address before people join in a browser, since [their key belongs to it](people-and-roles.md#name-a-person). To use
a domain of your own, add a [custom domain](https://developers.cloudflare.com/workers/configuration/routing/custom-domains/)
to `wrangler.toml`.

## Let in only your team

Find your account ID, which is the `id` that this prints:

```sh
openspot account show
```

Then put yourself in `server.toml`, in place of what it held:

```toml
[members]
alice = "<account ID>"

[roles.team]
members = ["alice"]
can = ["hello"]
```

Run `npx wrangler deploy` again. Now Hello answers only you, and anyone else gets an empty list.

## Add it to your panel

1. Search for Remote spots, press Return, and choose Add a server….
2. Type the address of your server, and turn on Authorize as you. Then press `⌘` Return.
3. Choose Hello, and press Create.

Its card says Hello alice.

## See also

- [Say who can run what](people-and-roles.md) adds your team, with a role for each job.
- [Write a spot for your team](write-a-spot.md) calls an API with a key that nobody sees.
- [Use your team's spots in a browser](../use/in-the-browser.md) is the page to send to a teammate with no Mac.
- [server.toml](../reference/server-toml.md) lists every key, and what `wrangler.toml` needs.
