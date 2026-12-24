export default {
  async open(_, env) {
    await env.store.open()
  },
  async review({ file }, env) {
    await env.store.open(undefined, { file })
  },
  /** A search ends with a row that opens the Store with the typed words in its search. */
  search(input) {
    const text = input["openspot.query"].trim()
    if (!text) return
    return [{ item: text, title: `Look in the Store for “${text}”`, icon: "bag", close: false }]
  },
  async press(input, env) {
    await env.store.open(undefined, { search: input["openspot.item"] })
  },
}
