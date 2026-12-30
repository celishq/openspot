---
draft: true
---

# Write a spot for your team

A spot on a server can use a key that nobody on your team sees, and it knows who presses.

Refunds gives money back through Stripe, up to $100.

`spots/refunds.spot/spot.toml`:

```toml
main = "refunds.js"
title = "Refunds"
icon = "creditcard"

[settings]
key = { type = "secret", title = "Stripe key" }

[actions.refund]
title = "Refund an order"
close = false
inputs.order = "text"
inputs.amount = "number"
```

`spots/refunds.spot/refunds.js`:

```js norun
const form = [
  { form: "refund", title: "Refund an order" },
  { field: "order", title: "Charge", placeholder: "ch_1", required: true },
  { field: "amount", title: "Amount", type: "number", required: true },
]

async function pay({ order, amount }, env) {
  const answer = await fetch("https://api.stripe.com/v1/refunds", {
    method: "POST",
    headers: { authorization: `Bearer ${await env.setting.get("key")}`, "idempotency-key": env.call.id },
    body: new URLSearchParams({ charge: order, amount: String(Math.round(amount * 100)) }),
  })
  if (!answer.ok) throw new Error(`Stripe answered ${answer.status}.`)
}

export default {
  show(input, env) {
    return [{ item: "refund", title: "Refund an order", detail: `As ${env.caller.name}`, icon: "creditcard", action: "refund" }]
  },
  async refund({ order, amount }, env) {
    if (order === undefined) return form
    if (!(amount > 0 && amount <= 100)) throw Object.assign(new Error("Refund between $0 and $100."), { status: 403 })
    await pay({ order, amount }, env)
    return [{ item: order, title: `Refunded $${amount}`, detail: order }]
  },
}
```

Each word is a function, as in [a spot in JavaScript](../further/javascript.md) on your Mac. Its `env` is another one: it has
no `openspot` command, since the spot runs far from any Mac. It fetches with `fetch`, from any address.

## Give it the key

In `server.toml`, name the variable that holds the key, and let a role run the spot:

```toml
[roles.support]
members = ["alice"]
can = ["refunds"]

[settings.refunds]
key = { env = "STRIPE_KEY" }
```

Then give Cloudflare the key, and deploy:

```sh norun
npx wrangler secret put STRIPE_KEY
npx wrangler deploy
```

To try it on your Mac, write `STRIPE_KEY=<a test key>` in `.dev.vars`, and keep that file out of your repository.

People never see a setting that the server gives. Any other setting of the spot is theirs to choose, as in
[Settings people choose](../remember/settings.md).

## Know who calls

`env.caller` holds the `name` of the person in `[members]`, their `roles`, and their `account`. Someone the server doesn't know
has no name.

## Let people find things in it

Someone who types an email or an order number on [the board of a browser](../use/in-the-browser.md#find-a-customer-or-an-order)
asks every spot that hears `search`. Say so in `spot.toml`:

```toml
[on]
search = true
```

Then answer the text with items, as you would on a Mac:

```js norun
async search(input) {
  const found = await findOrders(input["openspot.query"])
  return found.map(({ id, customer, total }) => ({
    item: id, title: `#${id} · ${customer}`, detail: total, icon: "shippingbox", action: `route push order/${id}`,
  }))
},
```

Answer nothing when you find nothing. The page shows your first five items, so put the best ones first. A press of an item does
what its `action` says.

## Refuse a call

To refuse a call, throw an error with a `status`, as Refunds does over $100. People see its words, so say what they can do.

The server checks each input before your code runs. A call with a wrong `type`, or without a `required` input, never reaches
your action. So Refunds doesn't mark its inputs `required`, or a press could not
[ask for them in a form](../act/forms.md).

Only the actions in `spot.toml` can be called, so a function that you export for yourself stays yours.

## Do it once

Each press is a new call with a new `env.call.id`. The server runs a signed action once, and refuses a copy of its request. A step
of [a job](approvals.md) keeps its id when it runs again, so give the id to a service such as Stripe, which then pays once.

## Keep an input out of the log

The server logs the inputs of each action. Mark one that holds something personal, such as an email:

```toml
inputs.contact = { type = "text", private = true }
```

The log leaves out only that input. The words of an error that you throw go in the log too, so don't repeat the value there.

## Call another spot of the server

A spot can use an action of another spot. Bind it in `spot.toml`:

```toml
[bindings]
orders = { spot = "orders" }
```

Then call it by that name, such as `await env.orders.find({ order })`. It gives back the outputs of the action, or `null`.

The call runs as the person who pressed, so one of their roles must name it too. Write `orders.find through refunds`, so they
[can't call it themselves](people-and-roles.md#keep-an-action-behind-a-spot).

## Know what it can't do

- **It has only the network.** A use such as `clipboard` stops the build.
- **It keeps no files.** Keep data in the service you call, or in [a database](databases.md).
- **A browser draws less than a Mac.** [What works in a browser](../use/in-the-browser.md#what-works-in-a-browser) lists it.

## See also

- [Run a spot by itself](by-itself.md) has it run each night.
- [Ask for approval](approvals.md) lets a lead agree to a larger refund.
- [The env of a call](../reference/server-toml.md#the-env-of-a-call) lists all that `env` holds.
- [See what people ran](../reference/server-toml.md#the-log) reads the log of each action.
