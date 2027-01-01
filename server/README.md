# openspot-server

`openspot-server` runs the spots of a team on Cloudflare Workers, or on a machine of your own. People use them on the panel of
[Openspot](https://github.com/celishq/openspot), or in a browser. The app needs no server.

- [Run a spot server for your team](../docs/server/start.md) goes from an empty folder to a first spot.
- [server.toml](../docs/reference/server-toml.md) lists every key, the calls and the log.

## The code

This folder is an npm package with its own checks and its own version. It takes nothing from the rest of the repo, so it can leave it, and
`test/package.test.ts` keeps it so.

| In `src/` | Is |
|---|---|
| `command.ts` | the `openspot-server` command, which builds a server's folder, writes its `wrangler.toml`, or starts it on this machine |
| `server.ts` | the routes, over one `SpotServer`: its spots, who may run them and its log |
| `access/` | who signed a call, their roles, and what those let them run |
| `spots/` | a spot, and each call of it with its inputs and settings |
| `files/` | what a spot keeps files through, `env.files`, the link that takes a file from a person, and the rules of a bucket |
| `databases/` | what a spot asks a database through, `env.sql`, and the driver of Postgres |
| `automatic/` | the runs that no person calls: when they are due, what they ran as, and how they ended |
| `entities/` | what several spots know about, such as a customer: its key, the spot that opens one, and what each spot does with it |
| `borrowed/` | what a sheet shows of other spots: sections, actions and whole sheets |
| `sheets/` | what the server draws itself: the sheets of the jobs and of the automatic runs |
| `jobs/` | the work that waits, and who approves it |
| [`channels/`](src/channels/README.md) | the channels, which the server also serves under `/channels` |
| `page/` | the page in a browser: `Page` holds it, `acts/` has what a person can do there, `sign-in/` lets a person in, `board/` has the cards, `search/` what every spot found, `spot/` the one that is open, and `motion/` moves it |
| `frame/` | the language that the app and a spot speak, and in `html/` its drawing |
| [`nostr/`](src/nostr/README.md) | events, keys, signed requests, gifts and a relay |
| `build/` | a server's folder, and the Worker it writes |
| `self-hosted/` | the server on a machine of your own: the `workerd` that runs it, and its config |
| `testing/` | a person and their signed calls, for the tests of a server |

## Work on it

```sh
npm ci
npm run verify                    # types, lint, tests and the build
npm run browser                   # the page in Chromium and WebKit
npm run demo                      # the page in each of its states on a made-up team, at http://localhost:8799
node test/browser/frames.ts       # draws the sample frames of the app into .temp/
npm run icons                     # writes the icons again from Lucide
```

`test/houses` runs a whole server in Cloudflare's runtime, and on this machine alone. The tests of the steps of a job, of a schedule and of a webhook run in both, and restart
the server in between. The tests of a database and of files need a Postgres and a storage that speaks S3, and are skipped without them. `npm run test:deps` starts both in Docker, from `compose.yaml`, and runs every test; `docker compose down` stops them. Some fixtures are copies of
files of the app, so the server answers what the app answers. When one differs, `scripts/check-server.sh` of the repo says how to copy it again.
