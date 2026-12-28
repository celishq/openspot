export default {
  show(_, env) {
    return [{ item: "hello", title: `Hello ${env.caller.name}`, detail: env.caller.roles.join(", ") }]
  },
  async refund({ order }, env) {
    const { amount } = await env.payments.find({ order })
    const { status } = await env.payments.refund({ order, amount })
    return [{ item: order, title: `Refund of $${amount}`, detail: status }]
  },
}
