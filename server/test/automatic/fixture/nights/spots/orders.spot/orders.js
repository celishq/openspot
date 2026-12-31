import { env as worker } from "cloudflare:workers"

const bytes = (text) => new TextEncoder().encode(text)

/** Whether `signature` is the HMAC of `body` with the secret setting, as hex. */
async function isSigned(body, signature, env) {
  const key = await crypto.subtle.importKey("raw", bytes(await env.setting.get("key")), { name: "HMAC", hash: "SHA-256" }, false, ["verify"])
  return crypto.subtle.verify("HMAC", key, Uint8Array.from(signature.match(/../g) ?? [], (pair) => Number.parseInt(pair, 16)), bytes(body))
}

export default {
  async show(_, env) {
    return [{ item: "a", title: "Orders" }, ...(await env.runs.recent())]
  },
  async webhook(request, env) {
    const url = new URL(request.url)
    if (request.method === "GET") return new Response(url.searchParams.get("challenge"))
    const body = await request.text()
    if (!(await isSigned(body, request.headers.get("signature") ?? "", env))) return new Response("Wrong signature", { status: 401 })
    const event = JSON.parse(body)
    if (event.type === "page") return new Response("<script>alert(1)</script>", { headers: { "content-type": "text/html", "set-cookie": "a=b" } })
    if (event.type === "json") return Response.json({ got: event.id, size: body.length }, { status: 202, headers: { "set-cookie": "a=b", "x-hook-secret": "s1" } })
    if (event.type === "broken") throw new Error("The key is sk_1.")
    if (event.type === "closed") throw Object.assign(new Error("Come back later."), { status: 429 })
    if (event.type === "stopped") await worker.JOB_RECORDS.get(worker.JOB_RECORDS.idFromName("jobs")).start(event.record, true)
    await env.job.start("paid", { type: event.type }, { once: event.id })
  },
  jobs: {
    async paid({ type }, job) {
      await job.step("put", (env) => {
        if (type === "unpaid") throw Object.assign(new Error("The bank said no."), { status: 402 })
        return env.shelf.put({ what: `${type} by ${env.caller.name}` })
      })
    },
  },
}
