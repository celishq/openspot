/** The rows that a command printed, one object of its keys for each block. */
function rows(text) {
  return text.split("\n\n").filter(Boolean).map((block) => Object.fromEntries(block.split("\n").map((line) => [line.slice(0, line.indexOf("=")), openspotText(line.slice(line.indexOf("=") + 1))])))
}

/** A printed value with its new lines and backslashes back. */
function openspotText(value) {
  return value.replace(/\\(n|\\)/g, (_, kind) => (kind === "n" ? "\n" : "\\"))
}

/** Each alias, with its target. */
async function aliases(env) {
  return rows(await env.alias.list()).filter((row) => row.item)
}

/** The route of the page that sets the alias of `target`: its spot, its run when it is an item, its title and its spot's name. */
function route({ spot, run, title, name }) {
  return `set:${encodeURIComponent(JSON.stringify({ spot, run, title, name }))}`
}

/** The target that the page of `input` sets, or nothing on another page. */
function target(input) {
  const at = input["openspot.route"] ?? ""
  return at.startsWith("set:") ? JSON.parse(decodeURIComponent(at.slice(4))) : undefined
}

/** The alias that `target` has in `known`. */
function own(known, { spot, run }) {
  return known.find((one) => one.spot === spot && one.run === run)
}

/** The page that sets one alias: what it opens, the word, and what the word opens now when it is taken. */
function page(at, known, word) {
  const taken = known.find((one) => one.item === word.trim().toLowerCase() && one !== own(known, at))
  return [
    { frame: "alias", class: "gap-0" },
    { box: "head", class: "gap-1.5 px-1.5 pt-2", children: [
      { text: "title", class: "font-heading", value: at.title },
      { text: "detail", class: "font-subheading text-secondary", value: at.run === undefined ? "Its alias puts it first in the search." : `From ${at.name}. Its alias puts it first in the search.` },
    ] },
    { box: "body", class: "gap-1.5 pt-3", children: [
      { field: "word", title: "Alias", placeholder: "A short word, such as gh", value: word },
      ...(taken ? [{ text: "taken", class: "font-detail text-warn px-1.5", value: `Opens ${taken.title} now. Save moves it here.` }] : []),
    ] },
    { box: "end", class: "gap-inner pt-4", children: [
      { button: "save", title: "Save", class: "bg-accent", shortcut: "return", close: false },
    ] },
  ]
}

/** The first page with no alias yet. */
function guide() {
  const steps = [["pick", "cursorarrow.rays", "Select an item and press ⌘K"], ["name", "character.cursor.ibeam", "Choose Set Alias… and type it"], ["use", "magnifyingglass", "Search for it, and it comes first"]]
  return [
    { frame: "", class: "gap-0" },
    { box: "head", class: "gap-1.5 px-1.5 pt-2", children: [{ text: "title", class: "font-heading", value: "Open things by a short word" }] },
    { box: "steps", class: "gap-3 px-1.5 pt-4", children: steps.map(([id, icon, words]) => ({ box: id, class: "flex-row items-center gap-3", children: [
      { picture: `${id}-icon`, class: "size-4 shrink-0 text-accent", value: icon },
      { text: `${id}-words`, class: "grow", value: words },
    ] })) },
    { box: "end", class: "gap-inner pt-4", children: [{ button: "new", title: "New alias", class: "bg-accent", shortcut: "return", close: false }] },
  ]
}

/** The list of the aliases, each with what it opens. */
function list(known) {
  return [
    { box: "list", role: "list", recents: false, new: "new" },
    { button: "press", title: "Change", close: false },
    { button: "delete", title: "Remove", shortcut: "cmd+backspace", confirm: "Removing the alias.", close: false },
    { button: "new", title: "New alias", shortcut: "cmd+n", scope: "spot", close: false },
    ...known.map((one) => ({
      item: one.item,
      title: one.item,
      detail: [one.title, ...(one.run === undefined ? [] : [one.name]), ...(one.found === "false" ? ["Not found"] : [])].join(" · "),
      icon: one.icon ?? "questionmark.square.dashed",
      action: `route push ${route(one)}`,
    })),
  ]
}

/** The spots an alias can open, for a new one. */
async function spots(env) {
  const found = rows(await env.spot.list()).filter((one) => one.item && ["panel", "search"].some((place) => (one.places ?? "").split(",").includes(place)))
  return [
    { box: "list", role: "list", recents: false },
    ...found.map((one) => ({ item: one.item, title: one.title, detail: one.detail, icon: one.icon, action: `route push --replace ${route({ spot: one.item, title: one.title, name: one.title })}` })),
  ]
}

export default {
  async show(input, env) {
    const at = target(input)
    if (input["openspot.route"] === "new") return spots(env)
    const known = await aliases(env)
    if (at) return page(at, known, own(known, at)?.item ?? "")
    return known.length ? list(known) : guide()
  },
  async word(input, env) {
    return page(target(input), await aliases(env), input["openspot.value"] ?? "")
  },
  async new(_, env) {
    await env.route.push("new", { title: "New Alias" })
  },
  async save(input, env) {
    const at = target(input)
    const word = (input.word ?? "").trim()
    const now = own(await aliases(env), at)?.item
    if (word) await env.alias.add(word, at.spot, at.run)
    else if (now) await env.alias.remove(now)
    await env.route.back()
  },
  async delete(input, env) {
    await env.alias.remove(input["openspot.item"])
  },
}
