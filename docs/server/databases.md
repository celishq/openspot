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
`wrangler.toml`:

```toml
[[hyperdrive]]
binding = "SHOP"
id = "<the id>"
localConnectionString = "postgres://user:password@localhost:5432/shop"
```

Then run `npx openspot-server wrangler`, which adds the flag that the driver needs.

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

## Show a long table

To list more orders than you'd load at once, let the spot load them as people scroll, and search them itself. In `spot.toml`:

```toml
[on]
"openspot.sheet.more" = true
"openspot.sheet.text" = true
```

In `orders.js`, one query then serves the first orders, the next ones and a search:

```js norun
const list = async (input, { sql }) => {
  const after = input['openspot.after'] ?? null
  const text = `%${input['openspot.value'] ?? ''}%`
  const orders = await sql.shop`
    select id, email, total, state from orders
    where (${after}::int is null or id < ${after}::int) and email ilike ${text}
    order by id desc limit 50`
  return orders.map(({ id, email, total, state }) => ({
    item: String(id), title: `#${id} · ${email}`, detail: `$${total}, ${state}`, action: `refund id=${id}`,
  }))
}

export default {
  show: list,
  'openspot.sheet.more': list,
  'openspot.sheet.text': list,
  async refund({ id }, env) {
    await env.sql.shop`update orders set state = 'refunded' where id = ${id}`
  },
}
```

- Go on from the last id, as here, and not with `offset`, which skips or repeats an order when a new one comes in.
- `refund` returns nothing, so the list shows again with the same search and the orders that were loaded.
- In a very large table, `ilike '%text%'` reads every row. A [trigram index](https://www.postgresql.org/docs/current/pgtrgm.html) in Postgres makes
  it fast.

### Let people sort it

`${}` takes a value, never the name of a column, so write each order into the query and let the value pick one. After a sort,
the last id alone doesn't say where the next orders start, so number the sorted orders and go on after its place:

```js norun
const list = async (input, { sql }) => {
  const sort = input['openspot.sort'] ?? '-id'
  const after = input['openspot.after'] ?? null
  const text = `%${input['openspot.value'] ?? ''}%`
  const orders = await sql.shop`
    with sorted as (
      select *, row_number() over (order by
        case when ${sort}::text = 'email' then email end,
        case when ${sort}::text = '-email' then email end desc,
        case when ${sort}::text = 'total' then total end,
        case when ${sort}::text = '-total' then total end desc,
        case when ${sort}::text = 'id' then id end,
        id desc) as place
      from orders where email ilike ${text})
    select id, email, total, state from sorted
    where place > coalesce((select place from sorted where id = ${after}::int), 0)
    order by place limit 50`
  return [
    { box: 'orders', role: 'list', 'column.id': 'Order', 'column.email': 'Email', 'column.total': 'Total', numbers: ['total'], sort },
    ...orders.map(({ id, email, total, state }) => ({
      item: String(id), parent: 'orders', title: `#${id} · ${email}`, detail: state,
      'data.id': `#${id}`, 'data.email': email, 'data.total': `$${total}`,
    })),
  ]
}
```

- This reads every order that the search finds, so it suits thousands of orders, not millions. For more, write one query for each
  order, each with an index.
- [A list with columns](../reference/blocks.md#a-list-with-columns) says what the keys of the box do.

## Give it only what it needs

A role in `server.toml` says who can run an action. The database user in the address says what your spots can do at all, so make a user for
the server, with rights only to the tables it needs.

A binding shows which spots use a database, but it doesn't guard it: [all spots run in one program](people-and-roles.md#know-what-roles-dont-cover).

## See also

- [Ask for approval](approvals.md) has a second person agree before a change. A job uses `env.sql` in its steps.
- [The env of a call](../reference/server-toml.md#the-env-of-a-call) lists all that `env` holds.
