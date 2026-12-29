const [ALONE, MOST] = [50, 100]

const FORM = [
  { form: "refund", title: "Refund", wait: "Refunding" },
  { field: "order", title: "Order", placeholder: "ch_1", required: true },
  { field: "amount", title: "Amount", type: "number", placeholder: "All of it" },
  { button: "refund", title: "Refund" },
]

export default {
  async show(_, env) {
    return [
      { item: "hello", title: `Hello ${env.caller.name}`, detail: env.caller.roles.join(", "), selectable: false },
      ...(await env.job.waiting()),
      { item: "refund", title: "Refund an order", icon: "creditcard", action: "refund" },
    ]
  },
  async refund({ order, amount }, env) {
    if (order === undefined) return FORM
    const found = await env.payments.find({ order })
    const given = amount ?? found.amount
    if (given > ALONE && given <= MOST) return env.job.start("large-refund", { order, amount: given }, { title: `Refund of $${given}` })
    const { status } = await env.payments.refund({ order, amount: given })
    return [{ item: order, title: `Refund of $${given}`, detail: status }]
  },
  jobs: {
    async "large-refund"({ order, amount }, job) {
      await job.approval("approve-refund", { show: { order, amount: `$${amount}` } })
      await job.step("refund", (env) => env.payments.refund({ order, amount }))
    },
  },
}
