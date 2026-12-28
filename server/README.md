# A spot server

A spot server is a folder with `server.toml`, `wrangler.toml` and `spots/`. It runs each spot of `spots/`, a `.js` file and its
`spot.toml`, for the people that `server.toml` names. A remote spot on a Mac draws what a spot answers, and one spot of the server can
call another.

## server.toml

```toml
url = { env = "SERVER_URL", default = "https://spots.example.com" }

[members]
alice = "<account ID>"
maria = "<account ID>"

[roles.support]
members = ["alice"]
can = ["support", "stripe.find", "stripe.refund"]

[roles.lead]
members = ["maria"]
can = ["support", "stripe.*"]

[roles.anyone]
can = ["feedback.send"]

[settings.stripe]
key = { env = "STRIPE_KEY" }

[log]
to = { env = "LOG_TO", default = "stdout" }
```

| Key | Is |
|---|---|
| `url` | the address people reach the server at, when a proxy such as Tailscale changes it, since each signature covers the address |
| `[members]` | each person by one name of your choice: their account ID, an `npub` for a key with no account, or a list of both, such as for a Mac and the page. An account keeps its roles when it replaces its key, and the server refuses the old key once it has seen the new one. An `npub` stays that one key |
| `[roles.<name>]` | who has the role, and what it `can` run: `*` is all, `support` and `support.*` each word of a spot, and `stripe.find` one action |
| `[roles.anyone]` | what everyone can run, with no signature; it takes no `members` |
| `[settings.<spot>]` | the settings that the server gives a spot. Each `secret` setting must be here, from a variable |
| `[log]` | where the [log](#the-log) goes: `stdout` or an `https` address |

- **Nothing is open unless a role names it.** A spot that no role of yours names answers 404 and stays out of `GET /spots`, and an action you can't run of a spot you see answers 403.
- **A value can come from a variable** in `url`, `[settings]` and `[log]`, as `{ env = "NAME", default = "…" }`. Members and roles can't, so only a change of the file gives access. A changed variable needs a new deploy.
- **A mistake stops the build,** such as a key it doesn't know, a role that names no member, or an action no spot has.

## The page

`GET /` gives a page that runs the spots in a browser, for people with no Mac. A person makes a passkey there, and the page shows a line such as
`maria = "npub1…"`. Add the line under `[members]`, give the name a role, and deploy.

- **The passkey makes the key.** The page derives a signing key from it, the same each time, and signs each call as the app does. The key stays in the memory of the page, and never reaches the server.
- **A key belongs to one address.** At another host the same person has another `npub`, so choose the address of the server before people join.
- **A change asks for the passkey again** when it was last used over 5 minutes ago.
- **The page draws what a sheet shows:** lists, layouts, forms, fields, menus, search, routes, and a `confirm` that can be undone. A view in Swift, a file field and a command such as `clipboard paste` say that they need the Mac app. It shows no peek, no card and no channel.

## Write a spot for a server

A word of the spot takes the inputs and an `env`:

| `env` | Is |
|---|---|
| `env.caller` | who called: `account`, their `name` in `[members]` and their `roles` |
| `env.call.id` | the id of the call. The same signed request sent again has the same id, and each call to a bound spot has one of its own |
| `env.<binding>.<action>()` | an action of another spot of the server, named in `[bindings]`; it gives back its outputs, or `null` |
| `env.settings` | each setting by name: the server's over the caller's over the default, with no secret |
| `env.setting.get(name)` | one setting, a secret too |
| `env.job` | starts [a job](#jobs-and-approvals), for a spot that has some |
| `env.limit()` | false past 5 calls a minute to the spot from one IP, by the rate limit `LIMIT` |

- **A bound call runs as the person who called.** Their own roles must name that action too, so no spot lends a power.
- **The person never sees what is the server's:** the `spot.toml` it serves leaves out `[bindings]` and each setting that the server gives.
- **To change something outside once,** pass `env.call.id` on, such as in Stripe's `Idempotency-Key`. A second press is a new call with a new id, so where one order may have one refund, make the key of the order. An unsigned call has a random id.
- **An input is checked before your code runs.** A call that lacks a `required` input, or whose input isn't of its `type`, `options` or `pattern`, answers 400. To ask a person for one, leave it not `required` and print a `form=`.
- **To refuse a call,** throw an error with a numeric `status`, such as `Object.assign(new Error("The feedback has no message."), { status: 400 })`. Any other error answers the frame `error=<why>`.
- **A spot can use only the network.** The server writes the `[uses.network]` of a spot that isn't open to anyone, so the app signs its calls.
- **The settings keep secrets apart, they don't guard against a spot's code.** The spots of a server run in one Worker, so review each one you deploy.

`test/fixture/shop` is a whole server like this: Support refunds an order through Stripe.

## Jobs and approvals

A job is work that outlives its call: it waits for days, goes on after a restart, and can ask a second person first.

```js
export default {
  refund({ order, amount }, env) {
    if (amount <= 50) return env.payments.refund({ order, amount })
    return env.job.start("large-refund", { order, amount }, { title: `Refund of $${amount}` })
  },
  jobs: {
    async "large-refund"({ order, amount }, job) {
      await job.approval("approve-refund", { show: { order, amount: `$${amount}` }, expires: "24h" })
      await job.step("refund", (env) => env.payments.refund({ order, amount }))
    },
  },
}
```

- **`env.job.start(name, input, { title })`** answers the row of the job, which opens its page. The same person who starts it again with the same input, while it is open, gets the same job and the same deadline.
- **`...(await env.job.waiting())`** in `show` adds the row "Waiting (1)" when there is something the caller asked for or may approve. The server draws the list and each page, on the Mac and in the browser.
- **`job.step(name, work)`** runs a part once, and keeps what it returns. A part that fails runs again, up to 3 times more, with the same `env.call.id`; one that throws an error with a `status` ends the job. Change things outside only in a step, since the code around the steps runs again after a restart. Each name is used once.
- **`job.approval(action, { show, expires })`** waits for a person, 24 hours unless `expires` gives another time, such as `90s`, `10m` or `7d`. A no, a withdrawal or no answer ends the job.

**Who approves is a role.** Declare the action, `[actions.approve-refund]`, and name it in `can`: `support.approve-refund`. The grant `support` alone doesn't give it, and `*` does.

- **Nobody approves their own request.** The server tells people apart by their name in `[members]`, so give each person one name.
- **What is approved is what was shown.** The input can't change, and an answer to an older question of the job doesn't count.
- **A job runs as the person who started it,** with the roles they have when each step runs.
- **The log gets each answer and each end,** under the id of the job. The server forgets a job 30 days after it ends.

The `wrangler.toml` of a server whose spots have jobs names the workflow and the record:

```toml
[[workflows]]
name = "jobs"
binding = "JOBS"
class_name = "Job"

[[durable_objects.bindings]]
name = "JOB_RECORDS"
class_name = "JobRecords"

[[migrations]]
tag = "v2"
new_sqlite_classes = ["JobRecords"]
```

## The calls

| Call | Answers |
|---|---|
| `GET /` | the page |
| `GET /spots` | the spots you may run, as items |
| `GET /spots/<id>/spot.toml` | the `spot.toml` of one |
| `POST /spots/<id>` | the frame of one word, whose lines are the body, at most 64 KB |

A signature is NIP-98 with the account in one more tag, `["account", <event>, …]`: the events of its 3060 chain, each as JSON, oldest
first. The key that signs is the last of the chain. A refusal is JSON, `{ "error": "<why>" }`: 400 for a body with no `arg=` or a wrong input, 401 for a
signature that doesn't hold, 403, 404 and 413 for a larger body.

## The log

Each action writes one line of JSON, a bound one its own: `time`, `call`, `spot`, `action`, `through` for the spot that called it, `account`,
`name`, `inputs`, `status` (`done`, `refused` or `failed`), `error` and `ms`. It holds the inputs as they came, so an input must hold no
secret. A word that is no action, such as `show`, writes none. The Workers Logs page shows stdout for 7 days. A line that the `https`
address doesn't take goes to stdout.

## The code

This folder is the npm package `openspot-server`, with its own checks and its own version. It takes nothing from the rest of the repo, and
`test/package.test.ts` keeps it so.

| Folder of `src/` | Is |
|---|---|
| `server.ts` | the routes, over one `SpotServer`: its spots, who may run them and its log |
| `access/` | members, roles and known accounts |
| `spots/` | a spot, and each call of it with its inputs and settings |
| `jobs/` | the work that waits, and who approves it |
| [`channels/`](src/channels/README.md) | the channels, which the server also serves under `/channels` |
| `page/` | the web page: its sign-in, its calls, and in `browser/` what runs in the browser |
| `frame/` | the language that the app and a spot speak, and in `html/` its drawing |
| [`nostr/`](src/nostr/README.md) | events, keys, signed requests, gifts and a relay |
| `build/` | reads a server's folder, and writes its Worker |
| `testing/` | a person and their signed calls, for the tests of a server |

`openspot-server build`, run in a server's folder, writes its Worker to `.temp/`. Under `wrangler dev`, `server.local.toml` goes over
`server.toml`. The `wrangler.toml` of the folder names that command as its `build`, `.temp/index.ts` as its `main`, and each binding and var of
`Env`, in `src/env.ts`.

```sh
npm ci
npm run verify
npm run browser
```

`test/jobs` runs whole servers in the runtime of Cloudflare and in `workerd` alone, and restarts them while a job waits. `npm run browser` uses the page in Chromium, with a passkey of its own, and in WebKit; `node test/browser/frames.ts` draws the sample frames of the app into
`.temp/`. `npm run icons` writes the icons again from Lucide.

`test/frame/samples/`, `test/fixture/cities.spot` and `cities.jsonl`, and `test/nostr/fixture/gifts.jsonl`, are copies of files of the app. A test runs each call
of `cities.jsonl` on a Worker built of that copy, so the server answers what the app answers. `scripts/check-server.sh` of the repo fails
when a copy differs, and says how to copy it again.
