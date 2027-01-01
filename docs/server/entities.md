---
draft: true
---

# Show a customer from several spots

A customer is in your database, in Stripe and in your support tool. Name it once, and Openspot puts what each spot knows about it on one page. An order, a company or a ticket works the same way.

## Name it

Give it a name in `server.toml`:

```toml
[entities.customer]
title = "Customers"
icon = "person"
key = "email"
list = "accounts"
```

| Key      | What it says                                                                             |
| -------- | ---------------------------------------------------------------------------------------- |
| `title`  | The title of its place on the board.                                                     |
| `detail` | The line under the title.                                                                |
| `icon`   | Its icon.                                                                                |
| `key`    | What names one: `"email"`, or a pattern, such as `{ pattern = "#[0-9]+" }`.              |
| `list`   | The spot whose list shows them all. It shows in place of that spot.                      |

`npx openspot-server build` and `start` name each thing that a spot takes and `server.toml` lacks. An entity can't have the name of a kind of value, such as `file` or `link`.

The server keeps nothing about a customer. A valid key is enough to open a page, and each spot says what it knows.

## Say what a row is about

A row names its customer in `entity.customer`:

```js norun
{ item: order.id, title: `#${order.id}`, "entity.customer": order.email }
```

The `⌘K` menu of that row then has Open Customer, and what every spot does with a customer.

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

- `facts` is a section of the page. The action prints items and their buttons. With no item, it has no section. The `title` of its `frame`, or else of the action, names the section, and its `name` names the customer.
- `actions` is a row in the `⌘K` menu, on the page and on every row about a customer. The first three also show as buttons at the foot of the page. Actions that are `destructive` come last, in red.

In the browser, the page shows at once, and a slow spot adds its section later, so give its action a `title`: the section then has its name from the start. When a spot fails, its section says why, and the others stay.

## Who sees what

Each section and each action needs a role that may run it, such as `can = ["stripe.subscriptions"]`. The log names the spot and the action, as when a person opens that spot.

An action from this menu goes straight to its spot. When a refund has to pass through another spot first, such as for an approval, leave `offers` off.
