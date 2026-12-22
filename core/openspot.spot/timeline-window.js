/** The Timeline: opens the window of everything your spots kept over the last week, and pauses the Timeline, resumes
 * it or deletes its last 15 minutes. */

export default {
  async open(_, env) {
    await env.timeline.open()
  },
  async command(input, env) {
    await this.open(input, env)
  },
  async pause(_, env) {
    await env.timeline.pause("1h")
    await env.notify("Timeline keeps nothing for an hour.")
  },
  async "delete-recent"(_, env) {
    const count = Number(await env.timeline.delete("15m")) || 0
    await env.notify(`Deleted ${count} ${count === 1 ? "entry" : "entries"}.`)
  },
  async resume(_, env) {
    await env.timeline.resume()
    await env.notify("Timeline keeps what you copy again.")
  },
}
