export default {
  async schedule(input, env) {
    await env.shelf.put({ what: `${input["openspot.cron"]} by ${env.caller.name}, ${Math.floor(input["openspot.late"] / 3600)} h late` })
    try {
      await env.shelf.clear()
    } catch (error) {
      await env.shelf.put({ what: error.message })
    }
    await env.job.start("nightly", {})
  },
  jobs: {
    async nightly(_, job) {
      await job.step("put", (env) => env.shelf.put({ what: `job of ${env.caller.name}` }))
    },
  },
}
