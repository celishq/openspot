const post = (name, env) => fetch("https://api.stripe.com/v1/refunds", { method: "POST", headers: { "idempotency-key": env.call.id }, body: name })

export default {
  go: ({ job }, env) => env.job.start(job, {}),
  jobs: {
    async lapses(_, job) {
      try {
        await job.approval("agree", { expires: "1s" })
      } catch {}
      await job.step("after", (env) => post("lapses", env))
    },
    async retries(_, job) {
      await job.step("send", async (env) => {
        if (!(await post("retries", env)).ok) throw new Error("Stripe is down.")
      })
    },
    async refuses(_, job) {
      await job.step("send", async (env) => {
        await post("refuses", env)
        throw Object.assign(new Error("The order is closed."), { status: 409 })
      })
    },
    async once(_, job) {
      await job.step("send", (env) => post("once", env).then(() => {}))
    },
    async twins(_, job) {
      await job.step("send", (env) => post("twins", env).then(() => {}))
      await job.step("send", (env) => post("twins", env).then(() => {}))
    },
    async unnamed(_, job) {
      await job.approval("nobody")
    },
    async never(_, job) {
      await job.approval("agree", { expires: "24 hours" })
    },
    async twice(_, job) {
      await job.approval("agree", { show: { part: "first" } })
      await job.approval("agree", { show: { part: "second" } })
    },
  },
}
