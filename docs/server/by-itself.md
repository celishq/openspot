---
draft: true
---

# Run a spot by itself

A spot of your server can also run with nobody there, such as each night at 2.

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

Only the server runs `schedule`. A person who calls it is refused, and a Mac that has the spot never runs it.

## See also

- [Ask for approval](approvals.md) has a person agree before a job goes on.
- [server.toml](../reference/server-toml.md) lists every key.
