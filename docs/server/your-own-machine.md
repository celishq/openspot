---
draft: true
---

# Run the server on your own machine

A spot server also runs with no Cloudflare, such as on a Linux machine in your office. It's the same folder, with the same
`server.toml` and spots, so you can move it either way. The machine needs [Node.js](https://nodejs.org) 22.18 or later.

## Start it

[Make the folder](start.md#make-the-folder), but leave out `wrangler.toml`. Then install the server with the two packages that run it:

```sh norun
npm install openspot-server workerd esbuild
npx openspot-server start
```

It says `The server listens at localhost:8787.` Open that address in a browser to see your spots.

After you change `server.toml` or a spot, stop it with `⌃C` and start it again. A job that waits goes on from where it was.

## Give it your keys

A setting such as `key = { env = "STRIPE_KEY" }` takes its value from the environment. You can also keep the values in a file `.env`
beside `server.toml`:

```text
STRIPE_KEY=<your key>
```

Keep `.env` and `data/` out of your repository.

## Let people reach it

People's accounts and passkeys need an `https` address, so put a proxy in front, such as [Caddy](https://caddyserver.com), which gets the
certificate for you. This is its whole `Caddyfile`:

```text
spots.example.com {
  reverse_proxy localhost:8787 {
    header_up cf-connecting-ip {remote_host}
  }
}
```

The `header_up` line tells the server who calls, for [`env.limit()`](../reference/server-toml.md#the-env-of-a-call). Without it,
everyone shares one limit.

Then say the address in `server.toml`, since each signature covers it:

```toml
url = "https://spots.example.com"
```

> **Important**
> Let people reach only the proxy. The server listens to its own machine alone, unless you start it with an address such as
> `--listen 0.0.0.0:8787`.

## Keep it running

The command runs until you stop it, and ends when the server does. Let your system start it again, such as with this service of systemd
in `/etc/systemd/system/spots.service`:

```text
[Service]
WorkingDirectory=/srv/team-spots
ExecStart=/usr/bin/npx openspot-server start
Restart=always
User=spots

[Install]
WantedBy=multi-user.target
```

## Back it up

The server keeps its jobs, the next time and the last runs of each spot that [runs by itself](by-itself.md), and the newest key of each account, in `data/`. Stop the server before you copy that folder.

## Know what differs

- **It keeps no channels.** People keep theirs on another server.
- **Its spots reach only public addresses.** A `fetch` to a private one, such as `10.0.0.5`, fails. [A database](databases.md) and [a bucket](files.md) can have one.
- **It runs as one process.** Never start two on the same `data/`.

## See also

- [Say who can run what](people-and-roles.md) adds your team, with a role for each job.
- [server.toml](../reference/server-toml.md) lists every key.
