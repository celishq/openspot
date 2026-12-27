/** Keeps texts that you use often, in your own order. Every change reads the list again in turn, so two quick changes
 * both land. */

const file = "snippets.json"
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

async function keep(input, env, title, content) {
  const id = newID()
  await change(env, (snippets) => [...snippets, { id, title: title || firstLine(content), content }])
  await finish(input, env, id)
}

function form(action, title, snippet) {
  return [
    { form: action, title },
    { field: "content", title: "Text", variant: "multiline", value: snippet.content, required: true },
    { field: "title", title: "Name", value: snippet.title },
  ]
}

function row({ id, title, content }) {
  return { item: id, title, detail: start(content), text: content }
}

async function list(env) {
  return [
    { box: "list", role: "list", hotkeys: true, new: "new", reorder: "move", children: (await load(env)).map(row) },
    { button: "press", title: "Copy", scope: "item" },
    { button: "paste", title: "Paste", shortcut: "cmd+return", scope: "item" },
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
    return list(env)
  },

  async press(input, env) {
    await env.clipboard.copy(undefined, { stdin: (await find(env, input["openspot.item"])).content })
    await env.notify("Copied")
  },

  async paste(input, env) {
    await env.clipboard.paste(undefined, { text: (await find(env, input["openspot.item"])).content })
  },

  async new(input, env) {
    const { title, content = "" } = input
    if (title !== undefined && content) return keep(input, env, title, content)
    await env.route.push(`new:${JSON.stringify({ title, content })}`, { title: "New snippet" })
  },

  /** Keeps a text that another spot or app hands over. */
  async save(input, env) {
    if (input.text.trim()) await keep(input, env, "", input.text)
  },

  async edit(input, env) {
    const { title = "", content = "" } = input
    if (!title && !content) return env.route.push(`edit:${input["openspot.item"]}`, { title: "Edit snippet" })
    const id = (input["openspot.route"] || "").replace(/^edit:/, "") || input["openspot.item"]
    const changed = { title: title || firstLine(content), content }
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
