---
draft: true
---

# Run a spot by itself

A spot of your server can also run with nobody there: at set times, such as each night at 2, or when a service such as Stripe calls it.

## Run at set times

Report counts the orders of the day before, and puts the number in your team's chat. `spots/report.spot/spot.toml`:

```toml
main = "report.js"
title = "Report"
icon = "chart.bar"

[on]
schedule = ["0 2 * * *"]

[settings]
chat = { type = "secret", title = "Address of the chat" }

[bindings]
orders = { spot = "orders" }
```

`spots/report.spot/report.js`:

```js norun
export default {
  async schedule(input, env) {
    await env.job.start("nightly", {})
  },
  jobs: {
    async nightly(input, job) {
      const { count } = await job.step("count", (env) => env.orders.count())
      await job.step("tell", async (env) => {
        const body = JSON.stringify({ text: `${count} orders yesterday` })
        const sent = await fetch(await env.setting.get("chat"), { method: "POST", body })
        if (!sent.ok) throw new Error(`The chat answered ${sent.status}.`)
      })
    },
  },
}
```

Let `schedule` only decide what to do, and give the work to [a job](approvals.md#do-each-step-once). A job tries a step again when it fails,
and goes on after a restart.

## Run when a service calls

Many services tell you what happened by a call to an address of yours, a webhook. Say that your spot takes them:

```toml
[on]
webhook = true
```

Its address is then `https://<your server>/spots/<id>/webhook`. Give that address to the service.

Your function `webhook` gets the [`Request`](https://developer.mozilla.org/docs/Web/API/Request) as it came. Disputes tells a lead when a
customer disputes a payment. Its secret setting `signing` holds the key that Stripe shows beside the address:

```js norun
const bytes = (text) => new TextEncoder().encode(text)
const unhex = (text = "") => Uint8Array.from(text.match(/../g) ?? [], (pair) => Number.parseInt(pair, 16))

async function isFromStripe(request, body, env) {
  const parts = (request.headers.get("stripe-signature") ?? "").split(",").map((part) => part.split("="))
  const time = parts.find(([name]) => name === "t")?.[1]
  if (!(Math.abs(Date.now() / 1000 - time) < 300)) return false
  const key = await crypto.subtle.importKey("raw", bytes(await env.setting.get("signing")), { name: "HMAC", hash: "SHA-256" }, false, ["verify"])
  const signatures = parts.filter(([name]) => name === "v1").map(([, value]) => unhex(value))
  const checks = await Promise.all(signatures.map((each) => crypto.subtle.verify("HMAC", key, each, bytes(`${time}.${body}`))))
  return checks.includes(true)
}

export default {
  async webhook(request, env) {
    const body = await request.text()
    if (!(await isFromStripe(request, body, env))) return new Response("Wrong signature", { status: 401 })
    const event = JSON.parse(body)
    if (event.type !== "charge.dispute.created") return
    await env.job.start("dispute", { charge: event.data.object.charge }, { once: event.id })
  },
  jobs: {
    async dispute({ charge }, job) {
      await job.step("flag", (env) => env.orders.flag({ charge }))
    },
  },
}
```

> **Important**
> Anyone who knows the address can call it, so check who does before you change anything. Each service says how in its own docs.

- **Act once.** Services send an event again when they aren't sure that it arrived. `once` takes the event's id, so the same event starts the
  same job, until 30 days after that job ends.
- **Answer soon.** Many services wait only a few seconds, so leave the work to the job.
- **Answer text or JSON.** Return a `Response` for a status or words of your own, such as for a service that tests the address. Of its headers, the type
  and those that start with `x-` go out, such as the `X-Hook-Secret` that some services want back. Anything else that you return answers 200.
- **An error answers 500** with no reason, and most services then try again. An error with a `status` answers that status with its words.
- **A body can be 2 MB** at most.

## Turn it on

Add this to `wrangler.toml` once, for all your spots, beside [what jobs need](approvals.md#turn-jobs-on). A server on your own machine needs none of
it.

```toml
[triggers]
crons = ["*/5 * * * *"]

[[durable_objects.bindings]]
name = "RUNS"
class_name = "AutomaticRuns"

[[migrations]]
tag = "v3"
new_sqlite_classes = ["AutomaticRuns"]
```

The line in `crons` stays as it is, whatever your spots do. It only makes sure that the server knows your new times within five minutes of a deploy.

## Say when

Each entry of `schedule` is a cron line of minute, hour, day, month and weekday, as [on a Mac](../react/on-a-schedule.md#run-at-set-times).
The times are in UTC, unless `server.toml` names a time zone:

```toml
timezone = "Europe/Berlin"
```

Your spot gets the line as `input["openspot.cron"]`. A time that the server missed runs once when it's back, and
`input["openspot.late"]` says by how many seconds.

If the server stops in the middle of a run, it runs again with the same `env.call.id`, up to three times. A run that throws an error doesn't
run again before its next time, so leave what can fail to the job.

## Say what it may do

A spot that runs by itself acts as itself, not as a person. It can do all its own work. To use another spot, it needs a role, by the
name `spot:<id>`:

```toml
[roles.automatic]
members = ["spot:report"]
can = ["orders.count"]
```

`spot:*` names every spot of the server. `env.caller.name` is `spot:report`, and so is the name in [the log](../reference/server-toml.md#the-log). A spot can ask for
[approval](approvals.md), but never gives it.

Only the server runs `schedule` and `webhook`. A person who calls the word is refused, and a Mac that has the spot never runs it.

## See what it did

The server lists the last runs of each spot on a sheet called Automatic Runs: when each one ran, how it ended, and why one failed. It keeps
100 that ended well, 100 that were refused and 100 that failed, for set times and for the webhook each, so calls with a wrong signature
never hide a failure. A run that started a job shows how that job ended too. Each set time says when it comes next, and has Run Now.

A role sees them when it names the word itself:

```toml
[roles.lead]
members = ["maria"]
can = ["report.schedule", "disputes.webhook"]
```

As with [approvals](approvals.md#say-who-approves), the grant `report` alone doesn't show them, and `*` shows them all. `report.schedule` also lets a
person press Run Now. The run still acts as the spot, and names who pressed.

A spot with no `show` opens on this sheet. In any other, add the item that leads to it. It's there only for people who may see the runs:

```js norun
async show(input, env) {
  return [{ item: "orders", title: "Orders" }, ...(await env.runs.recent())]
},
```

## See also

- [Ask for approval](approvals.md) has a person agree before a job goes on.
- [server.toml](../reference/server-toml.md) lists every key.
