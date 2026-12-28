/** Keeps links and folders, each named by its service and page. One link stands for one page, whatever its `www`, its
 * scheme or its last slash. Every change reads the list again in turn, so two quick changes both land. */

const file = "links.json"
const first = [
  { id: "downloads", title: "Downloads", url: "~/Downloads" },
  { id: "documents", title: "Documents", url: "~/Documents" },
  { id: "google", title: "Google", url: "https://www.google.com/search?q={query}", icon: "logo:google" },
  { id: "github", title: "GitHub", url: "https://github.com/search?q={query}", icon: "logo:github" },
]
const own = "Your order"
const readsAtOnce = 8

const isWeb = (url) => /^https?:\/\//i.test(url)
const isPath = (url) => /^[/~]/.test(url)
const plain = (text) => text.toLowerCase().replace(/[^\p{L}\p{N}]/gu, "")
const bare = (url) => url.replace(/^[a-z][a-z0-9+.-]*:(\/\/)?/i, "").replace(/^www\./i, "")
const host = (url) => bare(url).replace(/[/?#].*$/, "")
const place = (url) => (hasGaps(url) ? bare(url) : bare(url).replace(/[?#].*$/, "").replace(/\/+$/, ""))
const saysSignIn = (title) => /^(sign|log)[ -]?in\b|\b(sign|log)[ -]?in$/i.test(title)
const saysNothing = (title) => saysSignIn(title) || /^(home ?page|home|index|main page|start|untitled|welcome)?$/i.test(title)
const now = () => Math.floor(Date.now() / 1000)
const newID = () => `${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 10)}`

const hasGaps = (url) => openspot.gaps(url).names.length > 0
const asked = (url) => openspot.gaps(url).asked
const label = (name) => name.charAt(0).toUpperCase() + name.slice(1)

/** The web page whose icon and name stand for a link, or nothing when a gap hides its site. */
const source = (url) => (hasGaps(url) ? url.match(/^https?:\/\/[^/?#{}]+(?=[/?#]|$)/i)?.[0] : url)

/** The words that the address of a search holds, such as `cats` in `example.com/?q=cats`, and what lies around them. */
function searched(url) {
  if (!isWeb(url) || hasGaps(url)) return undefined
  const [, before, words, after] = url.match(/^([^?#]*[?#](?:.*?&)?(?:q|query|search|search_query|keywords?|term|k)=)([^&#]+)(.*)$/is) || []
  return words && { before, words, after }
}

/** A text of a link, or nothing when it names what was searched for. */
function lasting(text, words) {
  const spaced = (text) => ` ${text.toLowerCase().replace(/[^\p{L}\p{N}]+/gu, " ").trim()} `
  const said = spaced(decoded(words))
  return said.trim() && spaced(text || "").includes(said) ? "" : text
}

function decoded(words) {
  const text = words.replace(/\+/g, " ")
  try {
    return decodeURIComponent(text)
  } catch {
    return text
  }
}

/** A value as its part of an address takes it. A site keeps its port, and a path its slashes. */
function encoded(value, before) {
  if (isPath(before)) return value
  if (/^[a-z][a-z0-9+.-]*:\/\/[^/?#]*$/i.test(before)) return encodeURI(value.replace(/^https?:\/\//i, ""))
  const text = encodeURIComponent(value)
  return /[?#]/.test(before) ? text : text.replace(/%2F/g, "/")
}

function today() {
  const date = new Date()
  return [date.getFullYear(), date.getMonth() + 1, date.getDate()].map((part) => String(part).padStart(2, "0")).join("-")
}

/** What a page that asks for the gaps of a link was opened with. */
function filling(input) {
  const [, rest] = (input["openspot.route"] || "").match(/^fill:(.*)$/s) || []
  return rest ? JSON.parse(rest) : undefined
}

/** The text that comes with a press, from the search or from what the person handed over. */
const typed = (input) => (input["openspot.text"] ?? input.text ?? "").trim()

/** The address of a link with each gap filled, or nothing when a value is missing. */
async function filled(input, env, url) {
  const values = new Map(asked(url).map((name, index) => [name.toLowerCase(), input[`gap-${index}`] || (index ? "" : typed(input))]))
  if ([...values.values()].some((value) => !value)) return undefined
  const gaps = openspot.gaps(url)
  const names = gaps.names.map((name) => name.toLowerCase())
  if (names.includes("date")) values.set("date", today())
  if (names.includes("clipboard")) values.set("clipboard", await copied(env))
  return gaps.fill((name, before) => encoded(values.get(name), before))
}

async function copied(env) {
  const text = (await env.clipboard.read()).trim()
  if (!text) throw new Error("Copy some text first, since this link takes it from the clipboard.")
  return text
}

/** Runs `use` on the address of a link, or first opens a page that asks for its gaps and calls `action` with them. */
async function complete(input, env, action, use) {
  const link = await find(env, filling(input)?.id || input["openspot.item"])
  const url = await filled(input, env, link.url)
  if (url) return use(url, link)
  await env.route.push(`fill:${JSON.stringify({ action, id: link.id, text: typed(input) })}`, { title: link.title })
}

function open(input, env) {
  return complete(input, env, "fill", async (url, link) => {
    await env.open(url)
    await changeOne(env, link.id, (link) => ({ ...link, used: now() })).catch(() => {})
  })
}

function copy(input, env) {
  return complete(input, env, "copy", async (url) => {
    await env.clipboard.copy(undefined, { stdin: url })
    await env.notify("Copied")
  })
}

/** What two addresses of one page share. */
function key(url) {
  if (!isWeb(url)) return url
  const rest = bare(url).replace(/^[^/?#]*/, "").replace(/^\/+(?=[?#]|$)/, "").replace(/\/+$/, "")
  return host(url).toLowerCase() + rest
}

/** The name of a site as its address gives it: `Stripe` for `dashboard.stripe.com`. */
function brand(url) {
  const name = host(url).replace(/:[0-9]+$/, "")
  const parts = name.split(".")
  if (parts.length < 2 || /^[0-9.]+$/.test(name)) return name
  const [second, last] = parts.slice(-2)
  const label = parts.length > 2 && last.length === 2 && second.length <= 3 ? parts[parts.length - 3] : second
  return label.charAt(0).toUpperCase() + label.slice(1)
}

/** A page's title without the name of its site at the end or at the start. */
function without(names, title) {
  const isName = (text) => names.includes(plain(text))
  const end = title.match(/^(?<page>.*\S)\s+[|·•–—:-]\s+(?<name>[^|·•–—]+)$/)
  const page = end && isName(end.groups.name) ? end.groups.page : title
  const start = page.match(/^(?<name>[^|·•–—:]+?)(\s+[|·•–—-]|:)\s+(?<page>.+)$/)
  return start && isName(start.groups.name) ? start.groups.page : page
}

/** The name of a link: its service, then its page, such as `Stripe: Refunds`. */
function named(url, title = "", site = "") {
  const service = site && site.length <= 30 ? site : brand(url)
  const names = [service, brand(url), host(url)].map(plain).filter(Boolean)
  const page = without(names, title.replace(/\s+/g, " ").trim())
  if (saysNothing(page) || names.includes(plain(page))) return service
  return plain(page).startsWith(plain(service)) ? page : `${service}: ${page}`
}

/** A link with the name and the description that the person left out, first from the tab and then from the page. */
function described(link, isNamed, tab, page) {
  const titles = [tab.title, page.title]
  const title = titles.find((one) => one && !saysNothing(one)) || titles.find(Boolean)
  return {
    ...link,
    title: isNamed || !isWeb(link.url) ? link.title : named(link.url, title, tab.site || page.site),
    description: link.description || tab.description || page.description || "",
    original: title || link.original,
  }
}

/** The links in groups of one folder each, those with no folder first. */
function folders(links) {
  const names = ["", ...links.map((link) => link.folder || "")]
  return [...new Set(names)].map((name) => ({ name, links: links.filter((link) => (link.folder || "") === name) }))
}

function groups(links, order) {
  if (order === own) return folders(links)
  const date = order === "Recently added" ? "added" : "used"
  return [{ name: "", links: [...links].sort((one, other) => (other[date] || 0) - (one[date] || 0)) }]
}

async function load(env) {
  const text = await env.file.read(file).catch((error) => {
    if (error.cause === 1) return JSON.stringify(first)
    throw error
  })
  return text.trim() ? JSON.parse(text) : []
}

/** Changes the list, and keeps it as it was when the change fails. */
function change(env, edit) {
  return openspot.inTurn(async () => {
    try {
      const links = edit(await load(env))
      await env.file.write(file, { stdin: JSON.stringify(links) })
      return links
    } catch {
      throw new Error("Openspot couldn't change your links, so the list is as it was.")
    }
  })
}

const changeOne = (env, id, edit) => change(env, (links) => links.map((link) => (link.id === id ? edit(link) : link)))

async function find(env, id) {
  const link = (await load(env)).find((link) => link.id === id)
  if (!link) throw new Error("This link is gone.")
  return link
}

/** What a call gives of a link, with a full address, or nothing when its address has none. */
function given(values) {
  const text = (value) => (typeof value === "string" ? value.trim() : "")
  const url = text(values.url)
  const full = isPath(url) || /^[a-z][a-z0-9+.-]*:/i.test(url) ? url : `https://${url}`
  if (!url || (!isPath(url) && /\s/.test(openspot.gaps(url).fill(() => "")))) return undefined
  return { url: full, title: text(values.title), description: text(values.description), folder: text(values.folder) }
}

function checked(input) {
  const values = given(input)
  if (!values) throw new Error("Enter a link with no spaces, or a path.")
  return values
}

/** The name a link shows until its page is read. */
function firstName({ url, title }, tab) {
  return title || (isWeb(url) ? named(url, tab.title, tab.site) : url)
}

/** What a page says of itself, and nothing when it only asks to sign in. */
async function read(env, url) {
  const at = isWeb(url) && source(url)
  if (!at) return {}
  const [page = {}] = await env.link.read(at).then(openspot.blocks, () => [])
  if (at !== url) return { site: page.site }
  return saysSignIn(page.title || "") ? { site: page.site } : page
}

/** Fills in what the page of a link says, and leaves a name that changed since the save. */
async function describe(env, { id, url }, name, tab) {
  const page = await read(env, url)
  await changeOne(env, id, (link) => described(link, link.title !== name, tab, page))
}

/** Leaves the page of a form, and selects the link it saved. */
async function finish(input, env, id) {
  if (input["openspot.route"]) await env.route.back()
  await env.select(id)
}

/** Keeps a link, or fills in the one that already leads to its page. */
async function keep(input, env, tab) {
  const values = checked(input)
  const title = firstName(values, tab)
  const isSame = (link) => key(link.url) === key(values.url)
  const links = await change(env, (links) => {
    if (!links.some(isSame)) return [...links, { ...values, id: newID(), title, added: now() }]
    const said = Object.fromEntries(Object.entries(values).filter(([name, value]) => name !== "url" && value))
    return links.map((link) => (isSame(link) ? { ...link, ...said } : link))
  })
  const link = links.find(isSame)
  await describe(env, link, values.title ? undefined : title, tab)
  await finish(input, env, link.id)
}

function form(action, title, link) {
  return [
    { form: action, title },
    { field: "url", title: "Link", value: link.url, required: true, placeholder: "example.com" },
    { field: "title", title: "Name", value: link.title, placeholder: "From the page" },
    { field: "description", title: "Description", value: link.description, placeholder: "From the page" },
    { field: "folder", title: "Folder", value: link.folder, placeholder: "None" },
  ]
}

/** The icon that Openspot kept for each web link, by its address. */
async function icons(env, links) {
  const urls = [...new Set(links.map((link) => link.url).filter(isWeb).map(source).filter(Boolean))]
  if (!urls.length) return new Map()
  const pages = await env.link.read(urls, { cached: true }).then(openspot.blocks, () => [])
  return new Map(pages.map((page) => [page.url, page.icon]))
}

/** How a link with gaps differs from the others. One that may ask keeps the panel open until its press is done. */
function gapKeys(url) {
  const [name] = asked(url)
  return hasGaps(url) ? { action: "fill", close: name && "done", placeholder: name && label(name) } : {}
}

function row(link, icons) {
  const { id: item, title, url, folder } = link
  const keys = gapKeys(url)
  const hides = [isPath(url) && !hasGaps(url) ? "" : "reveal", searched(url) ? "" : "ask"].filter(Boolean)
  if (isPath(url)) return { item, title, detail: url, icon: hasGaps(url) ? "folder" : url, keywords: folder || undefined, hides, ...keys }
  const detail = link.description || place(url)
  const keywords = [place(url), brand(url), link.original, folder].filter((word) => word && word !== detail)
  return { item, title, detail, keywords, icon: icons.get(source(url)) || link.icon || "link", url: hasGaps(url) ? undefined : url, hides, ...keys }
}

/** Asks for each value that a link needs. */
function gapForm(link, { action, text }) {
  const fields = asked(link.url).map((name, index) => ({ field: `gap-${index}`, title: label(name), value: index ? "" : text, required: true }))
  return [{ form: action, title: link.title }, ...fields, { button: action, title: action === "fill" ? "Open" : "Copy", close: true }]
}

/** The links that take a text the person handed over. */
async function takers(env) {
  const links = (await load(env)).filter((link) => asked(link.url).length)
  if (!links.length) return [{ text: "none", value: "No link takes text yet. Put {query} in the address of one, such as example.com/search?q={query}." }]
  const kept = await icons(env, links)
  return [{ box: "list", role: "list", hotkeys: true, children: links.map((link) => row(link, kept)) }, copyButton]
}

const copyButton = { button: "copy", title: "Copy", shortcut: "cmd+return", scope: "item" }

async function list(env) {
  const links = await load(env)
  const order = env.settings.order || own
  const kept = await icons(env, links)
  const rows = groups(links, order).flatMap(({ name, links }, index) => {
    const items = links.map((link) => row(link, kept))
    if (!name) return items
    return [
      { text: `folder-${index}-head`, class: "font-section", value: name },
      { box: `folder-${index}`, children: items },
    ]
  })
  return [
    { box: "list", role: "list", hotkeys: true, new: "new", reorder: order === own ? "move" : undefined, children: rows },
    copyButton,
    { button: "reveal", title: "Show in Finder", shortcut: "cmd+r", scope: "item" },
    { button: "edit", title: "Edit", shortcut: "cmd+e", scope: "item", close: false },
    { button: "ask", title: "Ask for the Search Each Time", scope: "item", close: false },
    { button: "delete", title: "Delete", shortcut: "cmd+backspace", scope: "item", confirm: "Deleting the link.", close: false },
    { button: "new", title: "New link", shortcut: "cmd+n", scope: "spot", close: false, placeholder: "Link to add" },
  ]
}

/** The links that a script gives as JSON. */
function parsed(text) {
  try {
    const links = JSON.parse(text)
    if (Array.isArray(links)) return links
  } catch {}
  throw new Error('Links takes a JSON list, such as [{"url": "https://example.com", "folder": "Work"}].')
}

export default {
  async show(input, env) {
    const [, page, rest] = (input["openspot.route"] || "").match(/^(new|edit):(.*)$/s) || []
    if (page === "new") return form("new", "New link", JSON.parse(rest))
    if (page === "edit") return form("edit", "Edit link", await find(env, rest))
    const asking = filling(input)
    if (asking) return gapForm(await find(env, asking.id), asking)
    return input.text ? takers(env) : list(env)
  },

  press: open,
  fill: open,
  copy,

  async new(input, env) {
    if (input.title !== undefined && input.url) return keep(input, env, {})
    const { url = "", title = "", description = "", folder = "" } = input
    await env.route.push(`new:${JSON.stringify({ url, title, description, folder })}`, { title: "New link" })
  },

  add(input, env) {
    return keep(input, env, { title: input["openspot.title"], site: input["openspot.site"], description: input["openspot.description"] })
  },

  /** Adds each link whose page has none yet, all at once, then reads their pages. */
  async import(input, env) {
    const found = parsed(input.links)
    let added = []
    await change(env, (links) => {
      const keys = new Set(links.map((link) => key(link.url)))
      added = []
      for (const one of found) {
        const values = given(one || {})
        if (!values || /^javascript:/i.test(values.url) || keys.has(key(values.url))) continue
        keys.add(key(values.url))
        const title = isWeb(values.url) ? named(values.url, values.title) : values.title || values.url
        added.push({ ...values, id: newID(), title, original: values.title, added: Number(one.added) || now() })
      }
      return [...links, ...added]
    })
    for (let start = 0; start < added.length; start += readsAtOnce) {
      const batch = added.slice(start, start + readsAtOnce)
      const pages = await Promise.all(batch.map((link) => read(env, link.url)))
      const said = new Map(batch.map((link, index) => [link.id, { link, page: pages[index] }]))
      await change(env, (links) => links.map((link) => {
        const kept = said.get(link.id)
        return kept ? described(link, link.title !== kept.link.title, { title: kept.link.original }, kept.page) : link
      }))
    }
    return { added: added.length, skipped: found.length - added.length }
  },

  async edit(input, env) {
    if (!input.title && !input.url) return env.route.push(`edit:${input["openspot.item"]}`, { title: "Edit link" })
    const id = (input["openspot.route"] || "").replace(/^edit:/, "") || input["openspot.item"]
    const values = checked(input)
    const title = firstName(values, {})
    await changeOne(env, id, (link) => ({ ...link, ...values, title }))
    await describe(env, { id, url: values.url }, values.title ? undefined : title, {})
    await finish(input, env, id)
  },

  /** Puts a gap in place of what a saved search looked for. */
  async ask(input, env) {
    const id = input["openspot.item"]
    await changeOne(env, id, (link) => {
      const search = searched(link.url)
      if (!search) return link
      const [title, description, original] = [link.title, link.description, link.original].map((text) => lasting(text, search.words))
      return { ...link, url: `${search.before}{query}${search.after}`, title: title || brand(link.url), description, original }
    })
    await env.select(id)
    await env.notify("Asks for the search each time")
  },

  /** Puts a link beside another one, in that one's folder. */
  async move(input, env) {
    const { "openspot.item": id, "openspot.before": before, "openspot.after": after } = input
    await change(env, (links) => {
      const all = folders(links).flatMap((group) => group.links)
      const moved = all.find((link) => link.id === id)
      const rest = all.filter((link) => link.id !== id)
      const index = rest.findIndex((link) => link.id === (before || after))
      if (!moved || index < 0) return all
      return rest.toSpliced(before ? index : index + 1, 0, { ...moved, folder: rest[index].folder || "" })
    })
  },

  async delete(input, env) {
    await change(env, (links) => links.filter((link) => link.id !== input["openspot.item"]))
  },

  async reveal(input, env) {
    await env.open((await find(env, input["openspot.item"])).url, { reveal: true })
  },
}
