---
draft: true
---

# Show a customer from several spots

A customer is in your database, in Stripe and in your support tool. One of your spots shows the customer, and the others fill a part of its page. An order, a company or a ticket works the same way.

## Name it

Give it a name in `server.toml`, beside your databases and roles:

```toml
[entities.customer]
key = "email"
open = "customers"
```

| Key    | What it says                                                                |
| ------ | --------------------------------------------------------------------------- |
| `key`  | What names one: `"email"`, or a pattern, such as `{ pattern = "#[0-9]+" }`. |
| `open` | The spot that shows one.                                                    |

`npx openspot-server build` and `start` name each thing that a spot takes and `server.toml` lacks. An entity can't have the name of a spot, or of a kind of value, such as `file` or `link`.

The server keeps nothing about a customer. A valid key is enough to open a page, and each spot says what it knows.

## Make the spot that shows it

The spot `customers` prints a list, and a page for each customer. Openspot opens a customer with its key as the route:

```js norun
export default {
  async show(input, env) {
    const email = input["openspot.route"]
    if (!email) return list(env)
    return [
      { frame: "", title: await nameOf(email, env), detail: email, "entity.customer": email },
      { box: "orders", from: "orders.mine" },
      { box: "rest", from: "customer" },
    ]
  },
}
```

- `entity.customer` on the `frame` says who the page is about. What your spots do with a customer then shows in its `⌘K` menu, and the first three as buttons at its foot.
- `from = orders.mine` fills the box with what the action `mine` of the spot `orders` prints. Any page of a spot on your server can do this, with or without a customer.
- `from = customer` adds each other spot that knows the customer, also one you add later. To choose each part yourself, leave it out.

Each part has a small heading with the icon and name of its spot, and a press opens that spot. A part can't hold parts of its own.

To show the page before a slow spot answers, add `"openspot.parts" = true` to `[on]` in its `spot.toml`. When a spot fails, its part says why, and the others stay. A part with no items says Nothing here. A part shows only items, so one whose action prints something else, such as a text, says so.

The demo of this repo has such a spot to copy, in `server/demo/operator/spots/customers.spot`.

## Add to its page

An action that takes a customer gets the key as the input `customer`. `offers` says where it shows:

```toml
[actions.subscriptions]
takes = ["customer"]
offers = ["facts"]
inputs.customer = { type = "text", required = true }

[actions.cancel-all]
title = "Cancel All Subscriptions"
takes = ["customer"]
offers = ["actions"]
confirm = "Cancelling all subscriptions."
inputs.customer = { type = "text", required = true }
```

- `facts` is a part of the page. The action prints items and their buttons. With no item, it has no part.
- `actions` is a row in the `⌘K` menu, on the page and on every row about a customer. Actions that are `destructive` come last, in red.

A spot that prints no `show` of its own, only such parts and actions, stays off the board.

## Say what a row is about

A row of any spot names its customer in `entity.customer`:

```js norun
{ item: order.id, title: `#${order.id}`, "entity.customer": order.email }
```

Its `⌘K` menu then has Open Customer, and what every spot does with a customer.

## Who sees what

Each part and each action needs a role that may run it, such as `can = ["stripe.subscriptions"]`. The spot that shows the customer gets no right from it. The log names the spot and the action, as when a person opens that spot.

An action from this menu goes straight to its spot. When a refund has to pass through another spot first, such as for an approval, leave `offers` off.
