---
draft: true
---

# Ask for approval

Some actions need a second person, such as a refund over $50. A job asks them, waits for days if it must, and goes on when they
say yes, also after a deploy.

[Refunds](write-a-spot.md) pays up to $50 at once, and asks a lead about the rest. Declare the approval as an action in its
`spot.toml`:

```toml
[actions.approve]
title = "Approve a refund"
```

Then change what `refunds.js` exports:

```js norun
export default {
  async show(input, env) {
    return [
      ...(await env.job.waiting()),
      { item: "refund", title: "Refund an order", detail: `As ${env.caller.name}`, icon: "creditcard", action: "refund" },
    ]
  },
  async refund({ order, amount }, env) {
    if (order === undefined) return form
    if (!(amount > 0 && amount <= 100)) throw Object.assign(new Error("Refund between $0 and $100."), { status: 403 })
    if (amount > 50) return env.job.start("large-refund", { order, amount }, { title: `Refund of $${amount}` })
    await pay({ order, amount }, env)
    return [{ item: order, title: `Refunded $${amount}`, detail: order }]
  },
  jobs: {
    async "large-refund"({ order, amount }, job) {
      await job.approval("approve", { show: { order, amount: `$${amount}` }, expires: "24h" })
      await job.step("pay", (env) => pay({ order, amount }, env))
    },
  },
}
```

`job.approval` waits, and `job.step` does the work. `env.job.waiting()` adds an item such as Waiting (1) for the person who asked
and for each person who can answer. It opens the request, with Approve and Reject. The server draws that sheet, so your spot doesn't.

## Turn jobs on

Run this once, before you deploy your first spot with jobs. It adds the storage and the workflow that they need to `wrangler.toml`:

```sh norun
npx openspot-server wrangler
```

## Say who approves

A role approves when it names the action itself:

```toml
[roles.support]
members = ["alice", "maria"]
can = ["refunds"]

[roles.lead]
members = ["maria"]
can = ["refunds.approve"]
```

The grant `refunds` alone opens no approval. `*` opens them all.

Nobody approves their own request. The server knows people by their name in `[members]`, so
[give each person one name](people-and-roles.md#name-a-person).

> **Important**
> If Refunds pays through an action of another spot, let the role run that action only
> [through Refunds](people-and-roles.md#keep-an-action-behind-a-spot). A role that names the action alone lets people call it with no
> approval.

## Know how a request ends

| The request   | When                                                                 |
| ------------- | -------------------------------------------------------------------- |
| goes on       | A person approves it. The first answer counts.                       |
| is rejected   | A person rejects it, and gives a reason that the one who asked sees. |
| is withdrawn  | The one who asked takes it back.                                     |
| expires       | Nobody answers within `expires`, such as `90s`, `10m` or `7d`. It's 24 hours without it. |

People approve what they saw: the values of a request can't change. When someone asks for the same thing again while it waits, they
get the same request, with the same end.

## Do each step once

After a restart, a job goes on from the first step that isn't done. The code around the steps runs again, so change things
only inside a step, and give each step a name of its own.

The server also stops the code while a job waits, so a `finally` around `job.approval` runs before anyone has answered.

A step that fails runs up to 3 more times, with the same `env.call.id`. To end the job at once, throw an error with a `status`.

## Know what a job keeps

- A job runs as the person who started it. If they lose the role before a step runs, the job fails and says so.
- The server forgets a job 30 days after it ends. [The log](../reference/server-toml.md#the-log) keeps each answer.

## See also

- [Use your team's spots in a browser](../use/in-the-browser.md#answer-a-request) shows how people answer.
- [The env of a call](../reference/server-toml.md#the-env-of-a-call) lists what starts a job.
