/** Runs an `openspot` command, and fails with what it printed when it fails. */
function run(words) {
  const ran = openspot.call(words)
  if (ran.code !== 0) throw new Error((ran.stderr || ran.stdout || "").trim() || "Store cannot do that.")
}

export default {
  open() {
    run(["store", "open"])
  },
  review({ file }) {
    run(["store", "open", "--file", file])
  },
  /** A search ends with a row that opens the Store with the typed words in its search. */
  search(input) {
    const text = input["openspot.query"].trim()
    if (!text) return
    return [{ item: text, title: `Look in the Store for “${text}”`, icon: "bag" }]
  },
  press(input) {
    run(["store", "open", "--search", input["openspot.item"]])
  },
}
