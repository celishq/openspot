import { env } from "cloudflare:workers"
import { Client } from "pg"

/** The fields of Hyperdrive, since `workerd` leaves a password such as `p@ss` as it is in its `connectionString`, which is then no URL. */
const fieldsOf = ({ host, port, user, password, database }) => ({ host, port, user, password, database })

async function asked(work) {
  const client = new Client(typeof env.SHOP === "string" ? { connectionString: env.SHOP } : fieldsOf(env.SHOP))
  await client.connect()
  try {
    return await work(client)
  } finally {
    await client.end()
  }
}

export default {
  async add({ email }) {
    return asked(async (shop) => {
      await shop.query("insert into openspot_test_orders (email) values ($1)", [email])
      const { rows } = await shop.query("select id, email from openspot_test_orders where email = $1", [email])
      return rows.map(({ id, email }) => ({ item: String(id), title: email }))
    })
  },
}
