---
draft: true
---

# server.toml

`server.toml` says who may run what on a spot server, and which settings its spots get. It sits beside `wrangler.toml` and
`spots/`. [Run a spot server for your team](../server/start.md) makes the first one.

A mistake stops the build and names it, such as a key it doesn't know, a role that names no member, or an action that no spot has.

## Keys

| Key                 | Is                                                                                         |
| ------------------- | ------------------------------------------------------------------------------------------ |
| `url`               | The address people reach the server at, when a proxy changes it. Each signature covers the address. |
| `[members]`         | Each person by a name of your choice: an account ID, an `npub`, or a list of them. See [Name a person](../server/people-and-roles.md#name-a-person). |
| `[roles.<name>]`    | A role: its `members`, and what it `can` run. See [Give a role what it can run](../server/people-and-roles.md#give-a-role-what-it-can-run). |
| `[roles.anyone]`    | What everyone can run, with no signature. It takes only `can`.                             |
| `[settings.<spot>]` | The settings that the server gives a spot. Each `secret` setting of the spot must be here, from a variable. |
| `[databases]`       | Each database by a name of your choice, such as `shop = { env = "SHOP" }`: the variable or the Hyperdrive that holds it. See [Use a database](../server/databases.md). |
| `[files]`           | Each bucket of files by a name of your choice, such as `receipts = { env = "RECEIPTS" }`: the variable that holds its address. See [Keep files](../server/files.md). |
| `[entities.<name>]` | [What several spots know about](../server/entities.md), such as a customer. |
| `timezone`          | The time zone of [each schedule](../server/by-itself.md#say-when), and of the times on the sheets of jobs and automatic runs, such as `Europe/Berlin`. It's UTC without it. |
| `[log]`             | `to` is where [the log](#the-log) goes: `stdout`, or an `https` address.                   |

`url`, `to` and each setting take a text, or a variable of the server with a default:

```toml
url = { env = "SERVER_URL", default = "https://spots.example.com" }

[log]
to = "stdout"
```

Under `wrangler dev`, the keys of `server.local.toml` win over the file, so you can be a member of only your own copy.

## The env of a call

Each word of a spot takes its inputs and an `env`:

| `env`                      | Is                                                                                  |
| -------------------------- | ----------------------------------------------------------------------------------- |
| `caller`                   | Who calls: `name` in `[members]`, `roles`, and `account`, their account ID. For a spot that [runs by itself](../server/by-itself.md#say-what-it-may-do), `spot` is its id. |
| `call.id`                  | The id of the call. A step of a job keeps its id when it runs again. A call to a bound spot has its own. |
| `settings`                 | Each setting by its name, but no secret. The server's value wins over the person's, and that over the default. |
| `setting.get(name)`        | One setting, a secret too. It waits.                                                |
| `` sql.<binding>`…` ``      | Asks a database in `[bindings]`, and gives its rows. It waits. See [Write a query](../server/databases.md#write-a-query). |
| `files.<binding>`          | Keeps, lists, reads, links and deletes files in a bucket in `[bindings]`. Each waits. See [Work with files](../server/files.md#work-with-files). |
| `<binding>.<action>(inputs)` | Runs an action of a spot in `[bindings]`, and gives its outputs or `null`. It waits. |
| `limit()`                  | `false` past 5 calls a minute to the spot from one IP address, and always `true` in a job and at a set time. It waits, and needs `LIMIT` in [wrangler.toml](#wranglertoml). |
| `job.start(name, inputs, { title, once })` | Starts a job, and gives the item that opens it. The same `once` starts [the same job](../server/by-itself.md#run-when-a-service-calls). It waits. |
| `runs.recent()`            | The item that opens [the automatic runs](../server/by-itself.md#see-what-it-did), for a person who may see them, or nothing. It waits. |
| `job.waiting()`            | The item that opens what waits, or nothing. It waits.                               |

`job` is there only for a spot that exports `jobs`, and `runs` only for one with `schedule` or `webhook`. `sql` is there only for a spot that binds a database, and `files` only for one that binds a bucket. A binding can't have the name of another key of `env`.

A job takes its inputs and a `job`:

| `job`                                | Does                                                                      |
| ------------------------------------ | ------------------------------------------------------------------------- |
| `step(name, work)`                   | Runs `work(env)` once, and gives what it returned.                        |
| `approval(action, { show, expires })` | Waits for a person who can run `action`, and gives their name as `by`. `show` holds the values they see. |

[Ask for approval](../server/approvals.md) shows both.

## wrangler.toml

`npx openspot-server wrangler` writes this file, or adds what your spots need and it lacks: the first four bindings below with their migrations, a cron
trigger for schedules, and the flag for a database. It changes no other line. Commit the file, since its migrations tell Cloudflare what your live server
holds. `main` is `.temp/index.ts`, and `[build]` runs `npx openspot-server build`, which writes it, and fails when something is missing.

The server uses these bindings:

| Binding       | Kind                          | Needed for                                                     |
| ------------- | ----------------------------- | -------------------------------------------------------------- |
| `ACCOUNTS`    | Durable Object `KnownAccount` | People with an account. It refuses a key they replaced.        |
| `JOBS`        | Workflow `Job`                | [Jobs](../server/approvals.md#turn-jobs-on).                   |
| `JOB_RECORDS` | Durable Object `JobRecords`   | [Jobs](../server/approvals.md#turn-jobs-on).                   |
| `RUNS`        | Durable Object `AutomaticRuns` | [Spots that run by themselves](../server/by-itself.md#turn-it-on). |
| `LIMIT`       | Rate limit                    | `env.limit()`, and new channels.                               |
| `INBOXES`     | Durable Object `Inbox`        | [Channels](config.md#servers) that people keep on your server. |
| `SENDS`       | Rate limit                    | The messages of one channel.                                   |
| The name in `[databases]` | Hyperdrive        | [A database](../server/databases.md#name-the-database). It also needs the flag `nodejs_compat`. |

Channels also need the variable `HOLD`, the most seconds that a call waits for an answer, such as `55`.

## On your own machine

`npx openspot-server start` runs the folder [with no Cloudflare](../server/your-own-machine.md), and reads no `wrangler.toml`. It has every
binding above but the ones for channels. `--listen <host>:<port>` says where it listens, `localhost:8787` without it.

## The calls

| Call                        | Answers                                                              |
| --------------------------- | -------------------------------------------------------------------- |
| `GET /`                     | The page for [people in a browser](../use/in-the-browser.md).        |
| `GET /spots`                | The spots that the caller can run, as items. `data.sizes` holds the sizes of the card, and `data.searched=true` marks a spot that a search asks. The header `openspot-member` names the member who signed, percent-encoded. |
| `GET /spots/<id>/spot.toml` | The `spot.toml` of one, less its bindings and the settings that the server gives. |
| `POST /spots/<id>`          | The frame of one word, as [the protocol](protocol.md#a-spot-on-a-server) says. |
| `POST /spots/<id>/files`    | A link that takes [a file](../server/files.md#take-a-file-from-people) for an action, to a member who can run it. The body holds `arg`, the action, `input`, and the `name`, `size` and `type` of the file. The answer is JSON: `url` and `headers` for a `PUT` of the file, and `file`, the text to give the action as that input. |
| `/spots/<id>/webhook`, by any method | What the spot answers [a service](../server/by-itself.md#run-when-a-service-calls). It needs no signature of ours. |

A signature follows [NIP-98](https://github.com/nostr-protocol/nips/blob/master/98.md). A refusal is JSON, such as
`{ "error": "This server has no spot cities." }`:

| Status | When                                                                    |
| ------ | ----------------------------------------------------------------------- |
| 400    | The body names no word, or an input is missing or has the wrong type.   |
| 401    | The signature doesn't hold.                                             |
| 403    | The caller sees the spot, but can't run this word. Or the account replaced its key. |
| 404    | No role of the caller names the spot, or there is none. Or the spot declares no such action. |
| 409    | The request was answered already, changed, or expired. Or a copy of a signed action came. |
| 413    | The body is over 64 KB, or over 2 MB for a webhook.                      |

An error that a spot throws with a `status` answers that status. Any other error answers a frame, `error=<why>`.

## The log

Each action writes one line of JSON, and so does each search, each run at a set time or for a webhook, each answer to a request and the end of each job:

| Key       | Is                                                             |
| --------- | -------------------------------------------------------------- |
| `time`    | When it started.                                               |
| `call`    | The id of the call, or of the job.                             |
| `spot`, `action` | What ran.                                               |
| `through` | The spot that called it, when it wasn't the person.            |
| `account`, `name` | Who called. A spot that [runs by itself](../server/by-itself.md#say-what-it-may-do) has a name such as `spot:report`. |
| `inputs`  | The inputs as they came, without each one that is a `secret` or [`private`](spot-toml.md#an-input). A search has none, so the log never says what someone looked for. |
| `status`  | `done`, `refused` or `failed`.                                 |
| `error`   | Why it was refused or failed.                                  |
| `ms`      | How long it took.                                              |

A word that is no action, such as `show`, writes no line. A line that the `https` address doesn't take goes to `stdout`. On
Cloudflare, `npx wrangler tail` prints `stdout` as it comes.
