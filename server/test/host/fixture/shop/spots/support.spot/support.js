const FORM = [
  { form: "refund", title: "Refund", wait: "Refunding" },
  { field: "order", title: "Order", placeholder: "ch_1", required: true },
  { field: "amount", title: "Amount", type: "number", placeholder: "All of it" },
  { button: "refund", title: "Refund" },
]

export default {
  show(_, env) {
    return [
      { item: "hello", title: `Hello ${env.caller.name}`, detail: env.caller.roles.join(", "), selectable: false },
      { item: "refund", title: "Refund an order", icon: "creditcard", action: "refund" },
    ]
  },
  async refund({ order, amount }, env) {
    if (order === undefined) return FORM
    const found = await env.payments.find({ order })
    const given = amount ?? found.amount
    const { status } = await env.payments.refund({ order, amount: given })
    return [{ item: order, title: `Refund of $${given}`, detail: status }]
  },
}
