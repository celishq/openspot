export default {
  /** A search ends with a row that makes a spot of the typed words. */
  search(input) {
    const text = input["openspot.query"].trim()
    if (!text) return
    return [{ item: text, title: "Make a spot", detail: text, icon: "plus" }]
  },
  /** A pick hands the words to New spot, which opens its sheet with them in its field. */
  press(input) {
    const opened = openspot.call(["spot", "open", "openspot/new", "--query", input["openspot.item"]])
    if (opened.code !== 0) throw new Error((opened.stderr || "").trim() || "Openspot can't open New spot.")
  },
}
