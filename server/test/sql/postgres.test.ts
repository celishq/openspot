import { createRequire } from 'node:module'
import { fileURLToPath } from 'node:url'
import { afterAll, beforeAll, expect, it } from 'vitest'
import { membersOf, person } from '../../src/testing/person.ts'
import { Workerd } from '../workerd.ts'

type Postgres = { connect: () => Promise<void>; query: (sql: string) => Promise<{ rows: { email: string }[] }>; end: () => Promise<void> }

const { Client } = createRequire(import.meta.url)('pg') as { Client: new (options: { connectionString: string }) => Postgres }
const { POSTGRES_URL } = process.env
const given = POSTGRES_URL ? it : it.skip
const alice = person()
const server = new Workerd()
const text = JSON.stringify
let shop: Postgres | undefined

/** The config of a workerd that serves the bundle with `SHOP` as `binding`, and with `service` beside it. */
const configOf = (binding: string, service: string) => `using Workerd = import "/workerd/workerd.capnp";
const config :Workerd.Config = (
  services = [
    (name = "main", worker = (
      modules = [(name = "index.js", esModule = embed "index.js")],
      compatibilityDate = "2026-06-01",
      compatibilityFlags = ["nodejs_compat"],
      durableObjectNamespaces = [(className = "KnownAccount", uniqueKey = "accounts", enableSql = true)],
      durableObjectStorage = (localDisk = "data"),
      bindings = [(name = "ACCOUNTS", durableObjectNamespace = "KnownAccount"), (name = "SHOP", ${binding})],
    )),
    (name = "data", disk = (writable = true)),
    ${service},
  ],
  sockets = [(name = "http", service = "main")],
);
`

beforeAll(async () => {
  if (!POSTGRES_URL) return
  shop = new Client({ connectionString: POSTGRES_URL })
  await shop.connect()
  await shop.query('drop table if exists openspot_test_orders')
  await shop.query('create table openspot_test_orders (id serial primary key, email text)')
  await server.build(fileURLToPath(new URL('fixture/orders', import.meta.url)), `${membersOf({ alice })}[roles.member]\nmembers = ["alice"]\n`, {
    platform: 'node', conditions: ['workerd'], external: ['cloudflare:*', 'pg-native'],
    banner: { js: "import { createRequire } from 'node:module'; const require = createRequire('file:///')" },
  })
})
afterAll(async () => {
  await server.stop()
  await shop?.query('drop table openspot_test_orders')
  await shop?.end()
})

const { hostname, port, username, password, pathname } = new URL(POSTGRES_URL ?? 'postgres://none')
const [database, user, secret] = [pathname.slice(1), username, password].map((part) => text(decodeURIComponent(part)))
given.each([
  ['the Hyperdrive binding', `hyperdrive = (designator = "shop", database = ${database}, user = ${user}, password = ${secret}, scheme = "postgresql")`, `(name = "shop", external = (address = ${text(`${hostname}:${port || 5432}`)}, tcp = ()))`],
  ['its address, once the network allows a private one', `text = ${text(POSTGRES_URL ?? '')}`, '(name = "internet", network = (allow = ["public", "private"]))'],
])('lets a spot in workerd alone write and read Postgres through %s', async (_, binding, service) => {
  await server.start('config.capnp', configOf(binding, service))
  const emails = ["o'hara@example.com", "'); drop table openspot_test_orders; --", 'maria@example.com']
  const answers = await Promise.all(emails.map((email) => server.run('orders', alice, 'arg=add', `input.email=${email}`)))
  for (const [index, email] of emails.entries()) expect(answers[index], server.said).toContain(`title=${email}`)
  expect((await shop?.query('delete from openspot_test_orders returning email'))?.rows.map(({ email }) => email).sort()).toEqual([...emails].sort())
})
