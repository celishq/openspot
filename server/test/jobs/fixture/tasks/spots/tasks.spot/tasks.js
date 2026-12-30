const calls = []
const post = (name, env) => calls.push({ name, call: env.call.id })

export default {
  sent: ({ job }) => calls.filter(({ name }) => name === job).map(({ call }, index) => ({ item: String(index), title: call })),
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
        post("retries", env)
        if (calls.filter(({ name }) => name === "retries").length === 1) throw new Error("Stripe is down.")
      })
    },
    async refuses(_, job) {
      await job.step("send", async (env) => {
        post("refuses", env)
        throw Object.assign(new Error("The order is closed."), { status: 409 })
      })
    },
    async once(_, job) {
      await job.step("send", (env) => post("once", env))
    },
    async twins(_, job) {
      await job.step("send", (env) => post("twins", env))
      await job.step("send", (env) => post("twins", env))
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
