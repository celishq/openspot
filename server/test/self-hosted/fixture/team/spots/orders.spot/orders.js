const rowsOf = (orders) => orders.map(({ id, email, state }) => ({ item: String(id), title: email, detail: state }))

export default {
  add: async ({ email }, { sql }) => rowsOf(await sql.shop`insert into openspot_test_orders (email) values (${email}) returning *`),
  find: async ({ emails }, { sql }) => rowsOf(await sql.shop`select * from openspot_test_orders where email = any(${emails}) and state <> ${"gone"} order by id`),
  refund: ({ email }, env) => env.job.start("refund", { email }),
  break: (_, { sql }) => sql.shop`select * from openspot_test_nothing`,
  paste: ({ email }, { sql }) => sql.shop(`select * from openspot_test_orders where email = '${email}'`),
  jobs: {
    async refund({ email }, job) {
      await job.approval("approve")
      await job.step("refund", ({ sql }) => sql.shop`update openspot_test_orders set state = 'refunded' where email = ${email}`)
    },
  },
}
