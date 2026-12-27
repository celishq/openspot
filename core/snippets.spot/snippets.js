/** Keeps texts that you use often, in your own order. Every change reads the list again in turn, so two quick changes
 * both land. */

const file = "snippets.json"
const gap = /\{(\p{L}[\p{L}\p{N} _-]{0,39})\}/gu
const known = ["date", "clipboard"]
const newID = () => `${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 10)}`

async function load(env) {
  const text = await env.file.read(file).catch((error) => {
    if (error.cause === 1) return ""
    throw error
  })
  return text.trim() ? JSON.parse(text) : []
}

/** Changes the list, and keeps it as it was when the change fails. */
function change(env, edit) {
  return openspot.inTurn(async () => {
    try {
      await env.file.write(file, { stdin: JSON.stringify(edit(await load(env))) })
    } catch {
      throw new Error("Openspot couldn't change your snippets, so the list is as it was.")
    }
  })
}

async function find(env, id) {
  const snippet = (await load(env)).find((snippet) => snippet.id === id)
  if (!snippet) throw new Error("This snippet is gone.")
  return snippet
}

/** The names between braces in a snippet that fills its gaps, each once, such as `Name` in `Hi {Name}`. */
function gaps({ content, fills }) {
  const names = fills ? [...content.matchAll(gap)].map((match) => match[1]) : []
  return names.filter((name, index) => names.findIndex((other) => other.toLowerCase() === name.toLowerCase()) === index)
}

const asked = (snippet) => gaps(snippet).filter((name) => !known.includes(name.toLowerCase()))
const label = (name) => name.charAt(0).toUpperCase() + name.slice(1)
const today = () => new Date().toLocaleDateString(undefined, { dateStyle: "long" })

/** What a page that asks for the gaps of a snippet was opened with. */
function filling(input) {
  const [, page, rest] = (input["openspot.route"] || "").match(/^(fill|fill-paste):(.*)$/s) || []
  return page ? { page, ...JSON.parse(rest) } : undefined
}

/** The text that comes with a press, from the search or from what the person handed over. */
const typed = (input) => input["openspot.text"] ?? input.text ?? ""

/** The text of a snippet with each gap filled, or nothing when a value is missing. */
async function filled(input, env, snippet) {
  const names = gaps(snippet).map((name) => name.toLowerCase())
  if (!names.length) return snippet.content
  const values = new Map(asked(snippet).map((name, index) => [name.toLowerCase(), input[`gap-${index}`] || (index ? "" : typed(input))]))
  if ([...values.values()].some((value) => !value)) return undefined
  if (names.includes("date")) values.set("date", today())
  if (names.includes("clipboard")) values.set("clipboard", await copied(env))
  return snippet.content.replace(gap, (_, name) => values.get(name.toLowerCase()))
}

async function copied(env) {
  const text = await env.clipboard.read()
  if (!text.trim()) throw new Error("Copy some text first, since this snippet takes it from the clipboard.")
  return text
}

/** Runs `use` on the text of a snippet, or first opens a page that asks for its gaps. */
async function complete(input, env, page, use) {
  const snippet = await find(env, filling(input)?.id || input["openspot.item"])
  const text = await filled(input, env, snippet)
  if (text !== undefined) return use(text)
  await env.route.push(`${page}:${JSON.stringify({ id: snippet.id, text: typed(input) })}`, { title: snippet.title })
}

function copy(input, env) {
  return complete(input, env, "fill", async (text) => {
    await env.clipboard.copy(undefined, { stdin: text })
    await env.notify("Copied")
  })
}

function paste(input, env) {
  return complete(input, env, "fill-paste", (text) => env.clipboard.paste(undefined, { text }))
}

/** The first line with words, cut to 40 characters, which names a snippet with no name of its own. */
function firstLine(text) {
  const line = text.split("\n").find((line) => line.trim()) || ""
  return [...line.trimStart()].slice(0, 40).join("")
}

/** The start of a text on one line. */
function start(text) {
  return [...text.slice(0, 2000).replace(/\s+/g, " ")].slice(0, 200).join("")
}

/** Leaves the page of a form, and selects the snippet it saved. */
async function finish(input, env, id) {
  if (input["openspot.route"]) await env.route.back()
  await env.select(id)
}

async function keep(input, env, title, content, fills) {
  const id = newID()
  await change(env, (snippets) => [...snippets, { id, title: title || firstLine(content), content, fills }])
  await finish(input, env, id)
}

function form(action, title, snippet) {
  return [
    { form: action, title },
    { field: "content", title: "Text", variant: "multiline", value: snippet.content, required: true },
    { field: "title", title: "Name", value: snippet.title },
    { field: "fills", title: "Fill in {gaps}", type: "bool", value: snippet.fills === true },
  ]
}

/** How a snippet with gaps differs from the others. It keeps the panel open while a value is missing. */
function gapKeys(snippet, text) {
  if (!gaps(snippet).length) return { hides: "fill-paste" }
  const names = asked(snippet)
  const isReady = names.length <= (text ? 1 : 0)
  return {
    action: "fill",
    close: isReady ? undefined : false,
    placeholder: names.length ? label(names[0]) : undefined,
    hides: isReady ? "fill-paste" : "paste",
  }
}

function row(snippet, text) {
  const { id, title, content } = snippet
  return { item: id, title, detail: start(content), text: content, ...gapKeys(snippet, text) }
}

/** Asks for each value that a snippet needs. */
function gapForm(snippet, { page, text }) {
  const fields = asked(snippet).map((name, index) => ({ field: `gap-${index}`, title: label(name), value: index ? "" : text, required: true }))
  return [{ form: page, title: snippet.title }, ...fields, { button: page, title: page === "fill" ? "Copy" : "Paste", close: true }]
}

/** The snippets that take a text the person handed over. */
async function takers(env, text) {
  const snippets = (await load(env)).filter((snippet) => asked(snippet).length)
  if (!snippets.length) return [{ text: "none", value: "No snippet takes text yet. Put a {gap} in one, and turn on Fill in {gaps}." }]
  return [{ box: "list", role: "list", hotkeys: true, children: snippets.map((snippet) => row(snippet, text)) }, ...copies]
}

const copies = [
  { button: "press", title: "Copy", scope: "item" },
  { button: "paste", title: "Paste", shortcut: "cmd+return", scope: "item" },
  { button: "fill-paste", title: "Paste", shortcut: "cmd+return", scope: "item", close: false },
]

async function list(env) {
  return [
    { box: "list", role: "list", hotkeys: true, new: "new", reorder: "move", children: (await load(env)).map((snippet) => row(snippet)) },
    ...copies,
    { button: "edit", title: "Edit", shortcut: "cmd+e", scope: "item", close: false },
    { button: "delete", title: "Delete", shortcut: "cmd+backspace", scope: "item", confirm: "Deleting the snippet.", close: false },
    { button: "new", title: "New snippet", shortcut: "cmd+n", scope: "spot", close: false, placeholder: "Text to keep" },
  ]
}

export default {
  async show(input, env) {
    const [, page, rest] = (input["openspot.route"] || "").match(/^(new|edit):(.*)$/s) || []
    if (page === "new") return form("new", "New snippet", JSON.parse(rest))
    if (page === "edit") return form("edit", "Edit snippet", await find(env, rest))
    const asking = filling(input)
    if (asking) return gapForm(await find(env, asking.id), asking)
    return input.text ? takers(env, input.text) : list(env)
  },

  press: copy,
  fill: copy,
  paste,
  "fill-paste": paste,

  async new(input, env) {
    const { title, content = "", fills } = input
    if (title !== undefined && content) return keep(input, env, title, content, fills === true)
    await env.route.push(`new:${JSON.stringify({ title, content, fills: fills !== false })}`, { title: "New snippet" })
  },

  /** Keeps a text that another spot or app hands over. */
  async save(input, env) {
    if (input.text.trim()) await keep(input, env, "", input.text, false)
  },

  async edit(input, env) {
    const { title = "", content = "", fills } = input
    if (!title && !content) return env.route.push(`edit:${input["openspot.item"]}`, { title: "Edit snippet" })
    const id = (input["openspot.route"] || "").replace(/^edit:/, "") || input["openspot.item"]
    const changed = { title: title || firstLine(content), content, ...(fills === undefined ? {} : { fills }) }
    await change(env, (snippets) => snippets.map((snippet) => (snippet.id === id ? { ...snippet, ...changed } : snippet)))
    await finish(input, env, id)
  },

  /** Puts a snippet beside another one. */
  async move(input, env) {
    const { "openspot.item": id, "openspot.before": before, "openspot.after": after } = input
    await change(env, (snippets) => {
      const moved = snippets.find((snippet) => snippet.id === id)
      const rest = snippets.filter((snippet) => snippet.id !== id)
      const index = rest.findIndex((snippet) => snippet.id === (before || after))
      if (!moved || index < 0) return snippets
      return rest.toSpliced(before ? index : index + 1, 0, moved)
    })
  },

  async delete(input, env) {
    await change(env, (snippets) => snippets.filter((snippet) => snippet.id !== input["openspot.item"]))
  },
}
