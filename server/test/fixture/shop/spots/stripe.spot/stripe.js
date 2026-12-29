const LIMIT = 100

/** The JSON answer of Stripe to a call of `path`, made with the server's key; one with a body runs once for each call of this spot. */
async function stripe(path, env, body) {
  const headers = { authorization: `Bearer ${await env.setting.get("key")}`, ...(body && { "idempotency-key": env.call.id }) }
  const answer = await fetch(`https://api.stripe.com/v1/${path}`, { method: body ? "POST" : "GET", headers, body })
  if (!answer.ok) throw new Error(`Stripe answered ${answer.status}.`)
  return answer.json()
}

export default {
  async find({ order }, env) {
    return { amount: (await stripe(`charges/${order}`, env)).amount / 100 }
  },
  async refund({ order, amount }, env) {
    if (amount > LIMIT) throw new Error(`A refund over $${LIMIT} needs a lead.`)
    const body = new URLSearchParams({ charge: order, amount: String(amount * 100), "metadata[by]": env.caller.name })
    return { status: (await stripe("refunds", env, body)).status }
  },
}
