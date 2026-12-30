---
draft: true
---

# Use a database

A spot on a server can ask your Postgres, and nobody on your team sees its password. This spot lists the last orders of a shop, and marks
one as refunded.

`spots/orders.spot/spot.toml`:

```toml
main = "orders.js"
title = "Orders"
icon = "shippingbox"

[bindings]
shop = { database = "shop" }

[actions.refund]
title = "Mark as refunded"
inputs.id = "number"
```

`spots/orders.spot/orders.js`:

```js norun
const list = async ({ sql }) => {
  const orders = await sql.shop`select id, email, total, state from orders order by id desc limit 50`
  return orders.map(({ id, email, total, state }) => ({
    item: String(id), title: `#${id} · ${email}`, detail: `$${total}, ${state}`, action: `refund id=${id}`,
  }))
}

export default {
  show: (input, env) => list(env),
  async refund({ id }, env) {
    await env.sql.shop`update orders set state = 'refunded' where id = ${id}`
    return list(env)
  },
}
```

`env.sql.shop` is the database that the spot binds as `shop`. It takes a template and gives the rows.

## Name the database

In `server.toml`, name the variable that holds it. The address holds a password, so it never goes in the file:

```toml
[roles.support]
members = ["alice"]
can = ["orders"]

[databases]
shop = { env = "SHOP" }
```

Then connect it where your server runs.

**On Cloudflare,** make a [Hyperdrive](https://developers.cloudflare.com/hyperdrive/), which keeps connections to your database open:

```sh norun
npx wrangler hyperdrive create shop --caching-disabled --connection-string="postgres://user:password@db.example.com:5432/shop"
```

Without `--caching-disabled`, a list can still show an order as it was before the refund. Add the `id` that the command prints to
`wrangler.toml`, with the flag that the driver needs:

```toml
compatibility_flags = ["nodejs_compat"]

[[hyperdrive]]
binding = "SHOP"
id = "<the id>"
localConnectionString = "postgres://user:password@localhost:5432/shop"
```

`localConnectionString` is the database that `npx wrangler dev` uses, so give it one for tests.

**On your own machine,** put the address in the [environment or `.env`](your-own-machine.md#give-it-your-keys):

```text
SHOP=postgres://user:password@10.0.0.5:5432/shop
```

- A database on your own network needs no more. Your spots reach it only through `env.sql`. The connection isn't encrypted.
- For a database on the internet, end the address with `?sslmode=require`. The connection is then encrypted, and the server checks the
  certificate. This works only with a public address.

## Write a query

Put each value in the template with `${}`. The server sends it beside the query, so what someone types never becomes SQL:

```js norun
await env.sql.shop`select * from orders where email = ${email}`
await env.sql.shop`select * from orders where id = any(${ids})`
```

- Only a value can go in `${}`, not the name of a table or a column.
- `env.sql.shop(text)` fails, since a text could hold what someone typed.
- A `numeric` or `bigint` column comes as a text, such as `"90.00"`, and a date as a `Date`.
- Each query runs alone. To change two tables together, write one query using `with`.
- A query fails after 30 seconds. The spot then shows the words of the database, unless you catch the error.

## Give it only what it needs

A role in `server.toml` says who can run an action. The database user in the address says what your spots can do at all, so make a user for
the server, with rights only to the tables it needs.

A binding shows which spots use a database, but it doesn't guard it: [all spots run in one program](people-and-roles.md#know-what-roles-dont-cover).

## See also

- [Ask for approval](approvals.md) has a second person agree before a change. A job uses `env.sql` in its steps.
- [The env of a call](../reference/server-toml.md#the-env-of-a-call) lists all that `env` holds.
