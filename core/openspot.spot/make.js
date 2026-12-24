export default {
  /** A search ends with a row that makes a spot of the typed words. */
  search(input) {
    const text = input["openspot.query"].trim()
    if (!text) return
    return [{ item: text, title: "Make a spot", detail: text, icon: "plus", close: false }]
  },
  /** A pick hands the words to New spot, which opens its sheet with them in its field. */
  async press(input, env) {
    await env.spot.open("openspot/new", { query: input["openspot.item"] })
  },
}
