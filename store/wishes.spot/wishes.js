// Wishes: keeps product links with their name, picture and price, and shares them as a list.
// The list is Wishes.md, in the folder of the setting Keep in, or else in the data folder of Wishes. Each type is a
// "## Type" heading, and each wish one line of it, with its picture on the next:
//
//   - [Таємниця таємниць](https://sens.in.ua/taiemnytsia-taiemnyts/) — 830 UAH — in hardcover
//     ![](https://sens.in.ua/cover.webp)

const builtin = ["Books", "Clothes", "Gadgets", "Home", "Beauty", "Toys", "Sports", "Other"]
const order = { Books: 1, Clothes: 2, Gadgets: 3, Home: 4, Beauty: 5, Toys: 6, Sports: 7, Other: 99 }
const icons = { Books: "book", Clothes: "tshirt", Gadgets: "headphones", Home: "sofa", Beauty: "sparkles", Toys: "puzzlepiece", Sports: "figure.run" }
const before = { USD: "$", EUR: "€", GBP: "£", JPY: "¥", CAD: "CA$", AUD: "A$", INR: "₹", KRW: "₩" }
const after = { UAH: "₴", PLN: "zł" }
const scale = { UAH: 40, PLN: 4, JPY: 200, INR: 100, KRW: 1000, CZK: 20, SEK: 10, NOK: 10, DKK: 10, HUF: 400 }
const symbols = [[/\$/, "USD"], [/€/, "EUR"], [/£/, "GBP"], [/₴|грн/i, "UAH"], [/¥/, "JPY"], [/zł/i, "PLN"], [/₹/, "INR"], [/₩/, "KRW"]]
const codes = /(?<![A-Za-z])(USD|EUR|GBP|UAH|PLN|CHF|CZK|SEK|NOK|DKK|HUF|RON|BGN|TRY|ILS|AED|JPY|CNY|INR|KRW|CAD|AUD|NZD|BRL|MXN|SGD|HKD)(?![A-Za-z])/
const tracking = /^(utm_\w+|gclid|gbraid|wbraid|gad_\w+|fbclid|yclid|msclkid|mc_[ce]id|_ga|_gl|srsltid)=/i
const dash = "—"
const word = (body) => new RegExp(`(?<![\\p{L}\\p{N}_])(?:${body.replaceAll("\\w", "[\\p{L}\\p{N}_]")})(?![\\p{L}\\p{N}_])`, "iu")
const kinds = [
  ["Books", word(String.raw`books?|novel|paperback|hardcover|kindle|isbn|audiobook|manga|книг\w*|книжк\w*|роман\w*|література|литература|комікс\w*|манга`)],
  ["Gadgets", word(String.raw`phones?|iphone|ipad|macbook|laptop|tablet|headphones?|earbuds|airpods|camera|keyboard|mouse|monitor|charger|speaker|console|playstation|xbox|nintendo|drone|smartwatch|watch|electronics|gadgets?|usb|ssd|gpu|router|смартфон\w*|телефон\w*|ноутбук\w*|планшет\w*|навушник\w*|наушник\w*|годинник\w*|часы|колонк\w*|камер\w*|фотоапарат\w*|клавіатур\w*|клавиатур\w*|монітор\w*|монитор\w*|електронік\w*|электроник\w*|гаджет\w*|техніка|техника|консол\w*`)],
  ["Clothes", word(String.raw`shirts?|t-shirts?|dress(es)?|jeans|jackets?|sneakers?|shoes?|boots|hoodies?|sweaters?|coats?|skirts?|pants|trousers|shorts|socks|scarf|hat|cap|clothing|clothes|apparel|fashion|одяг\w*|одежд\w*|сукн\w*|плать\w*|футболк\w*|куртк\w*|взутт\w*|обув\w*|кросівк\w*|кроссовк\w*|светр\w*|свитер\w*|штан\w*|джинс\w*|пальт\w*|худі|худи|шкарпетк\w*|носк\w*|спідниц\w*|юбк\w*`)],
  ["Home", word(String.raw`sofa|bookcases?|bookshel\w+|lamp|chair|table|desk|mug|pillow|blanket|kitchen|furniture|vase|candle|rug|shelf|bedding|cookware|home decor|homeware|меблі|мебель|ламп\w*|крісл\w*|кресл\w*|стіл|стол|чашк\w*|посуд\w*|подушк\w*|ковдр\w*|одеял\w*|кухн\w*|ваз\w*|свічк\w*|свеч\w*|килим\w*|ковер|полиц\w*|постіль\w*|постель\w*`)],
  ["Beauty", word(String.raw`perfume|fragrance|lipstick|skincare|serum|shampoo|makeup|cosmetics?|moisturi[sz]er|beauty|парфум\w*|парфюм\w*|духи|помад\w*|сироват\w*|шампун\w*|косметик\w*|крем\w*|макіяж|макияж`)],
  ["Toys", word(String.raw`lego|toys?|puzzles?|board game|dolls?|plush|games?|іграшк\w*|игрушк\w*|лего|пазл\w*|настільн\w* гр\w*|настольн\w* игр\w*|ляльк\w*|кукл\w*`)],
  ["Sports", word(String.raw`yoga|bike|bicycle|dumbbells?|fitness|running|tent|ski|snowboard|football|basketball|tennis|hiking|sports?|йог\w*|велосипед\w*|гантел\w*|фітнес|фитнес|намет\w*|палатк\w*|лиж\w*|спорт\w*`)],
]

const clean = (text) => String(text ?? "").replace(/[\t\r\n]+/g, " ").trim()
const linkIn = (text) => (String(text ?? "").match(/https?:\/\/[^\s<>"]+/) || [""])[0]
const hex = (text) => encodeURIComponent(text).replace(/%([0-9A-F]{2})|(.)/g, (_, code, one) => (code ?? one.charCodeAt(0).toString(16).padStart(2, "0")).toLowerCase())
const unhex = (text) => { try { return decodeURIComponent(String(text).replace(/(..)/g, "%$1")) } catch { return "" } }
const typeID = (type) => "t" + hex(type)

function idOf(link, title) {
  let a = 0x811c9dc5, b = 0x01000193
  for (const char of link || title) {
    const code = char.codePointAt(0)
    a = Math.imul(a ^ code, 0x01000193) >>> 0
    b = Math.imul(b ^ code, 0x811c9dc5) >>> 0
  }
  return "w" + (a.toString(16).padStart(8, "0") + b.toString(16).padStart(8, "0")).slice(0, 12)
}

/** A link with no tracking words, such as utm_source or gclid, so that a shared list is short. */
function untrack(link) {
  const [, head, query, tail] = link.match(/^([^?#]*)\?([^#]*)(.*)$/s) || []
  if (head === undefined) return link
  const kept = query.split("&").filter((pair) => !tracking.test(pair)).join("&")
  return head + (kept ? "?" + kept : "") + tail
}

/** The price and the currency that a typed price, such as "1.299,50 грн", holds. */
function priced(text) {
  let number = (String(text ?? "").replace(/[\s   ]/g, "").match(/\d[\d.,]*/) || [""])[0].replace(/[.,]+$/, "")
  if (number.includes(",") && number.includes(".")) {
    number = number.lastIndexOf(",") > number.lastIndexOf(".") ? number.replace(/\./g, "").replace(",", ".") : number.replace(/,/g, "")
  } else if (/^\d+,\d{1,2}$/.test(number)) number = number.replace(",", ".")
  else if (number.includes(",")) number = number.replace(/,/g, "")
  else if (/^\d{1,3}(\.\d{3})+$/.test(number)) number = number.replace(/\./g, "")
  const value = Number(number)
  const price = /^\d+(\.\d+)?$/.test(number) && value > 0 ? value.toFixed(2).replace(/\.00$/, "") : ""
  const upper = String(text ?? "").toUpperCase()
  const symbol = symbols.find(([pattern]) => pattern.test(upper))
  return { price, currency: symbol ? symbol[1] : (upper.match(codes) || [])[1] || "" }
}

/** The currency of a price typed with none: the one of the shop's country, or else of the Mac's region. */
function region(link, env) {
  const end = String(link ?? "").replace(/^[a-z]+:\/\//i, "").replace(/[/:?#].*/, "").replace(/.*\./, "")
  const countries = { ua: "UAH", pl: "PLN", uk: "GBP", jp: "JPY", cz: "CZK" }
  if (countries[end]) return countries[end]
  if (/^(de|fr|es|it|nl|be|at|ie|pt|fi|gr|ee|lv|lt|sk|si|lu|hr|eu)$/.test(end)) return "EUR"
  return env.currency || ""
}

function money(price, currency) {
  const shown = Number(price).toFixed(2).replace(/\.00$/, "")
  if (before[currency]) return before[currency] + shown
  if (after[currency]) return shown + " " + after[currency]
  return currency ? shown + " " + currency : shown
}

function range(price, currency) {
  const m = scale[currency] || 1
  const steps = [25, 50, 100, 250, 500]
  const at = steps.findIndex((step) => price < step * m)
  if (at === 0) return [1, "Under " + money(25 * m, currency)]
  if (at > 0) return [at + 1, money(steps[at - 1] * m, currency) + " – " + money(steps[at] * m, currency)]
  return [6, "Over " + money(500 * m, currency)]
}

/** Where Wishes.md is: in the folder of Keep in, or else in the data folder of Wishes. */
function book(env) {
  const folder = clean(env.settings.folder)
  return folder ? folder.replace(/\/+$/, "") + "/Wishes.md" : "Wishes.md"
}

function readBook(env) {
  const answer = openspot.call(["file", "read", book(env)])
  return answer.code === 0 ? answer.stdout : ""
}

/** Each wish of Wishes.md, and each type in the order of its headings. */
function parse(text) {
  const wishes = []
  const types = []
  let type = "Other"
  for (const raw of text.split("\n")) {
    const line = raw.replace(/\r$/, "")
    const heading = line.match(/^##\s+(.+?)\s*#*\s*$/)
    if (heading) {
      type = heading[1]
      if (!types.includes(type)) types.push(type)
      continue
    }
    const picture = line.match(/^\s+!\[[^\]]*\]\((\S+?)\)\s*$/)
    if (picture && wishes.length) {
      wishes[wishes.length - 1].picture = picture[1]
      continue
    }
    const item = line.match(/^\s*[-*+]\s+(.+?)\s*$/)
    if (!item) continue
    let title = "", link = "", rest = ""
    const linked = item[1].match(/^\[((?:\\.|[^\]\\])*)\]\(([^)\s]*)\)(.*)$/)
    if (linked) {
      title = linked[1].replace(/\\(.)/g, "$1")
      link = linked[2]
      rest = linked[3]
    } else {
      const parts = item[1].split(new RegExp(`\\s+${dash}\\s+`))
      title = parts[0]
      rest = parts.length > 1 ? ` ${dash} ` + parts.slice(1).join(` ${dash} `) : ""
    }
    const parts = rest.replace(new RegExp(`^\\s*${dash}\\s*`), "").split(new RegExp(`\\s+${dash}\\s+`)).filter(Boolean)
    let price = "", currency = ""
    const amount = parts.length ? parts[0].match(/^(\d+(?:\.\d+)?)(?:\s+([A-Z]{3}))?$/) : null
    if (amount) {
      price = amount[1]
      currency = amount[2] || ""
      parts.shift()
    }
    title = clean(title)
    if (!title && !link) continue
    wishes.push({ id: idOf(link, title), type, price, currency, title, link, picture: "", notes: clean(parts.join(` ${dash} `)) })
  }
  return { wishes, types }
}

/** Wishes.md of these wishes: the built-in types in their order, then your own, each even with no wish, and Other last. */
function write(wishes, own) {
  const of = {}
  const listed = []
  for (const wish of wishes) {
    const type = clean(wish.type) || "Other"
    if (!of[type]) { of[type] = []; listed.push(type) }
    of[type].push(wish)
  }
  const types = [...new Set([...builtin.filter((type) => type !== "Other"), ...own, ...listed, "Other"])]
    .filter((type) => of[type] || own.includes(type))
  let text = "# Wishes\n"
  for (const type of types) {
    text += `\n## ${type}\n` + (of[type] ? "\n" : "")
    for (const wish of of[type] || []) {
      const title = clean(wish.title)
      const link = clean(wish.link).replace(/ /g, "%20").replace(/\(/g, "%28").replace(/\)/g, "%29")
      let line = link ? `- [${title.replace(/([\\[\]])/g, "\\$1")}](${link})` : `- ${title}`
      if (wish.price) line += ` ${dash} ${wish.price}` + (wish.currency ? " " + wish.currency : "")
      if (clean(wish.notes)) line += ` ${dash} ${clean(wish.notes)}`
      text += line + "\n"
      if (clean(wish.picture)) text += `  ![](${clean(wish.picture)})\n`
    }
  }
  return text
}

function ownTypes(types) {
  return types.filter((type) => !builtin.includes(type))
}

async function save(env, wishes, own) {
  const kept = openspot.call(["file", "write", book(env)], write(wishes, own))
  if (kept.code === 0) return true
  await env.toast(`Wishes can't write Wishes.md in ${clean(env.settings.folder) || "its folder"}. Choose another folder under Keep in, in its Settings.`)
  return false
}

/** The rows of the list, each in its section: by type, or by price range. */
function arrange(wishes, group) {
  return wishes.map((wish, index) => {
    const type = wish.type || "Other"
    if (group === "Price") {
      const [key, section] = wish.price ? range(Number(wish.price), wish.currency) : [9, "No price"]
      return { keys: [key, wish.currency, Number(wish.price) || 0], section, wish }
    }
    return { keys: [order[type] ?? 50, type, -index], section: type, wish }
  }).sort((a, b) => {
    for (let at = 0; at < 3; at++) {
      if (a.keys[at] < b.keys[at]) return -1
      if (a.keys[at] > b.keys[at]) return 1
    }
    return 0
  })
}

function shop(link) {
  return String(link ?? "").replace(/^[a-z]+:\/\//, "").replace(/^www\./, "").replace(/[/?#].*/, "")
}

function detail(wish, group) {
  return [wish.price ? money(wish.price, wish.currency) : "", group === "Price" ? wish.type : "", shop(wish.link), wish.notes].filter(Boolean).join(" · ")
}

function list(env) {
  const { wishes, types } = parse(readBook(env))
  const group = env.settings.group === "Price" ? "Price" : "Type"
  const blocks = [{ frame: "", recents: "false", detail: wishes.length === 1 ? "1 wish" : wishes.length > 1 ? `${wishes.length} wishes` : undefined }]
  blocks.push({ field: "search", type: "search", placeholder: "Search wishes" })
  blocks.push({ items: "items" })
  blocks.push({
    item: "add", parent: "items", title: "Add wish", icon: "plus.circle.fill", pin: "top", close: "false", "open.title": "Add Wish",
    wait: "Reading the page", hides: ["edit", "remove"], detail: wishes.length ? undefined : "Press Return, then paste a product link",
  })
  let section = null, sections = 0
  for (const { section: name, wish } of arrange(wishes, group)) {
    if (name !== section) {
      section = name
      blocks.push({ box: `s${++sections}`, parent: "items", title: name })
    }
    const type = wish.type || "Other"
    const picture = /^https:\/\//.test(wish.picture) ? wish.picture : icons[type] || "gift"
    const words = detail(wish, group)
    blocks.push({
      item: wish.id, parent: `s${sections}`, title: wish.title, detail: words, icon: picture, url: wish.link || undefined,
      keywords: `${shop(wish.link)},${type}`, "open.title": wish.link ? "Open in Browser" : undefined,
    })
    if (/^https:\/\//.test(wish.picture)) {
      blocks.push({ peek: `p${wish.id}`, parent: wish.id, class: "flex-col gap-part" })
      blocks.push({ picture: `i${wish.id}`, parent: `p${wish.id}`, icon: wish.picture, class: "size-32 rounded-inner" })
      blocks.push({ text: `n${wish.id}`, parent: `p${wish.id}`, title: wish.title, class: "font-title" })
      blocks.push({ text: `d${wish.id}`, parent: `p${wish.id}`, title: words })
    }
  }
  if (ownTypes(types).length) {
    blocks.push({ item: "types", parent: "items", title: "Your types", detail: "The types you added, to delete", icon: "tag", pin: "bottom", route: "types", hides: ["edit", "remove"] })
  }
  blocks.push({
    item: "share", parent: "items", title: "Share list", detail: `Copies your wishes as text, ${group === "Price" ? "by price range" : "by type"}`,
    icon: "square.and.arrow.up", pin: "bottom", "open.title": "Copy List", hides: ["edit", "remove"],
  })
  blocks.push({ button: "edit", parent: "items", title: "Edit", icon: "pencil", shortcut: "cmd+e", close: "false", wait: "Reading the page" })
  blocks.push({ button: "remove", parent: "items", title: "Remove", icon: "trash", shortcut: "cmd+backspace", confirm: "Press again to remove this wish", close: "false" })
  return blocks
}

/** Your types, the page of the types you added, where ⌘⌫ deletes one. */
function typesPage(env) {
  const blocks = [{ frame: "", recents: "false" }, { items: "items" }]
  for (const type of ownTypes(parse(readBook(env)).types)) blocks.push({ item: typeID(type), parent: "items", title: type, icon: "tag" })
  blocks.push({ button: "remove", parent: "items", title: "Delete Type", icon: "trash", shortcut: "cmd+backspace", confirm: "Press again to delete this type", close: "false" })
  return blocks
}

/** What the page of a link gives: from the web, or else from a tab of the same link open in a browser. */
/** The type of a wish, from the words of its page's title and kind and of its link. */
function typeOf(page, link) {
  const words = [page.title, page.kind, link].filter(Boolean).join(" ")
  const type = kinds.find(([, pattern]) => pattern.test(words))?.[0] ?? "Other"
  return type === "Gadgets" && /kindle edition/i.test(words) ? "Books" : type
}

async function readPage(link, env) {
  const first = (text) => openspot.blocks(text)[0] || {}
  let page = {}
  try { page = first(await env.page.read(link)) } catch {}
  if (page.read === "true") return page
  try {
    const tab = first(await env.page.read(link, { tab: true }))
    if (tab.title) return tab
  } catch {}
  return { title: page.title || "", read: "false" }
}

/** The form of a wish, for a new one and an edit alike. */
function wishForm(title, wish, env, page = {}) {
  const type = wish.type || "Other"
  const blocks = [{ frame: "", type: "form", title }]
  blocks.push({ field: "link", title: "Link", placeholder: "A product link, if it has one", value: wish.link || "" })
  blocks.push({
    field: "name", title: "Name", required: "true", placeholder: "What it is", value: wish.title || undefined,
    ...(page.read === "false" && wish.link ? { detail: "From the link: the shop hides its page. Open it in your browser, then try again.", tone: "warn" } : {}),
  })
  const price = { field: "price", title: "Price" }
  if (wish.price) price.value = wish.price + (wish.currency ? " " + wish.currency : "")
  else {
    const guess = region(wish.link, env)
    price.placeholder = "Such as 250" + (guess ? " " + guess : "")
    if (page.app && !page.picture) Object.assign(price, { detail: `To read the price, turn on Allow JavaScript from Apple Events in ${page.app}.`, tone: "warn" })
    else if (page.read === "true") price.detail = "The page shows no price."
  }
  blocks.push(price)
  blocks.push({ field: "notes", title: "Notes", placeholder: "Such as size M or a colour", value: wish.notes || undefined })
  blocks.push({ choice: "type", title: "Type", value: typeID(type) })
  const { types } = parse(readBook(env))
  for (const one of [...new Set([...builtin, ...ownTypes(types), type])]) blocks.push({ option: typeID(one), title: one })
  blocks.push({ option: "new", title: "Add type…", icon: "plus" })
  blocks.push({ field: "picture", title: "Picture", placeholder: "A link to an image", value: wish.picture || undefined })
  return blocks
}

/** The wish that a sent form holds, kept as <id> in its place in the list. */
async function keep(id, input, env, pageCurrency) {
  const link = untrack(linkIn(clean(input.link)))
  let { price, currency } = priced(input.price)
  currency = currency || pageCurrency || region(link, env)
  if (!price) currency = ""
  let picture = clean(input.picture)
  if (/^http:\/\//.test(picture)) picture = "https://" + picture.slice(7)
  if (!/^https:\/\//.test(picture)) picture = ""
  const wish = { id, type: unhex(String(input.type ?? "").replace(/^t/, "")) || "Other", price, currency, title: clean(input.name), link, picture, notes: clean(input.notes) }
  const { wishes, types } = parse(readBook(env))
  const at = wishes.findIndex((one) => one.id === id)
  if (at >= 0) wishes[at] = wish
  else wishes.push(wish)
  env.cache.set("draft", "")
  if (!(await save(env, wishes, ownTypes(types)))) return null
  return idOf(link, wish.title)
}

/** Add type…, an option of Type: on Save, the wish waits while a form of one field asks for the new type, and its
 * answer brings the wish back with it chosen. It gives the form to show, or nothing when the call was neither. */
async function retype(id, title, input, env) {
  if (input.type === "new") {
    env.cache.set("draft", JSON.stringify({ id, link: clean(input.link), name: clean(input.name), price: clean(input.price), picture: clean(input.picture), notes: clean(input.notes) }))
    return [{ frame: "", type: "form", title: "New type" }, { field: "newtype", title: "Name", placeholder: "Such as Plants", required: "true" }]
  }
  const added = clean(input.newtype)
  let draft = null
  try { draft = JSON.parse(env.cache.get("draft") || "null") } catch {}
  if (!added || !draft || draft.id !== id) return null
  const { wishes, types } = parse(readBook(env))
  await save(env, wishes, [...new Set([...ownTypes(types), added])].filter((type) => !builtin.includes(type)))
  const { price, currency } = priced(draft.price)
  return wishForm(title, { link: draft.link, title: draft.name, price, currency, type: added, picture: draft.picture, notes: draft.notes }, env)
}

async function add(input, env) {
  const asked = await retype("add", "New wish", input, env)
  if (asked) return asked
  const typed = clean(input.link) || clean(input["item.url"]) || clean(input.url) || clean(input.text)
  const link = untrack(linkIn(typed))
  const name = clean(input.name)
  if (!link && name) {
    await keep(`w${Date.now()}`, input, env, "")
    return
  }
  if (!link && typed) return wishForm("New wish", { title: typed }, env)
  if (!link) {
    return [{ frame: "", type: "form", title: "New wish" }, { field: "link", title: "Link or name", placeholder: "Paste a product link, or type what it is", required: "true" }]
  }
  const { wishes } = parse(readBook(env))
  const there = wishes.find((wish) => wish.link === link)
  if (there) {
    await env.select(there.id)
    await env.toast("This link is already in your wishes.")
    return
  }
  let cached = null
  try { cached = JSON.parse(env.cache.get("page") || "null") } catch {}
  if (cached?.link !== link || !name) {
    const page = cached?.link === link && cached.page?.read === "true" ? cached.page : await readPage(link, env)
    env.cache.set("page", JSON.stringify({ link, page }))
    if (!name) return wishForm("New wish", { link, title: page.title, price: page.price, currency: page.currency, type: typeOf(page, link), picture: page.picture }, env, page)
  }
  const kept = await keep(`w${Date.now()}`, input, env, cached?.page?.currency || "")
  env.cache.set("page", "")
  if (kept) await env.select(kept)
}

/** The form of a wish that is there. A wish that lacks its picture or its price reads its page again for them. */
async function edit(id, input, env) {
  const asked = await retype(id, "Edit wish", input, env)
  if (asked) return asked
  const wish = parse(readBook(env)).wishes.find((one) => one.id === id)
  if (!wish) return
  if (clean(input.name)) {
    const kept = await keep(id, input, env, wish.currency)
    if (kept) await env.select(kept)
    return
  }
  const shown = { ...wish }
  if (wish.link && (!wish.picture || !wish.price)) {
    const page = await readPage(wish.link, env)
    if (page.read === "true" && !shown.price && page.price) Object.assign(shown, { price: page.price, currency: page.currency })
    if (!shown.picture && page.picture) shown.picture = page.picture
  }
  return wishForm("Edit wish", shown, env)
}

async function share(env) {
  const group = env.settings.group === "Price" ? "Price" : "Type"
  let text = "My wishlist\n"
  let section = null
  for (const { section: name, wish } of arrange(parse(readBook(env)).wishes, group)) {
    if (name !== section) { section = name; text += `\n${name}\n` }
    text += `• ${wish.title}${wish.price ? ` — ${money(wish.price, wish.currency)}` : ""}\n`
    if (wish.notes) text += `  Note: ${wish.notes}\n`
    if (wish.link) text += `  ${wish.link}\n`
  }
  openspot.call(["clipboard", "copy"], text)
  await env.toast("Copied your list. Paste it into a message.")
}

/** Keep in, in the Settings of Wishes: asks for a folder and keeps the list there. A folder that holds a Wishes.md
 * already keeps its own list. Else the list moves into it, and the one it leaves goes to the Trash. */
async function move(env) {
  const picked = clean(await env.folder.pick())
  if (!picked || picked === clean(env.settings.folder)) return
  const there = openspot.call(["file", "read", picked + "/Wishes.md"]).code === 0
  const text = readBook(env)
  if (!there && text) {
    if (openspot.call(["file", "write", picked + "/Wishes.md"], text).code !== 0) {
      await env.toast(`Wishes can't write Wishes.md in ${picked}.`)
      return
    }
    openspot.call(["file", "remove", book(env)])
  }
  await env.setting.set("folder", picked)
  await env.toast(!there && text ? `Moved your list to ${picked}/Wishes.md.` : `Wishes now reads ${picked}/Wishes.md.`)
}

export default {
  show(input, env) {
    return input.route === "types" ? typesPage(env) : list(env)
  },

  async press(input, env) {
    if (input.item === "add") return add(input, env)
    if (input.item === "share") return share(env)
    const link = input["item.url"] || parse(readBook(env)).wishes.find((wish) => wish.id === input.item)?.link
    if (link) await env.browser.open(link)
  },

  edit(input, env) {
    return edit(input.item, input, env)
  },

  wish(input, env) {
    return add(input, env)
  },

  search(input) {
    const link = clean(input.text)
    return [{ item: "add", title: "Add to Wishes", icon: "gift", close: "false", "open.title": "Add Wish", wait: "Reading the page", detail: link, url: link }]
  },

  async remove(input, env) {
    const id = String(input.item ?? "")
    const { wishes, types } = parse(readBook(env))
    if (id.startsWith("t")) {
      const gone = unhex(id.slice(1))
      await save(env, wishes.map((wish) => (wish.type === gone ? { ...wish, type: "Other" } : wish)), ownTypes(types).filter((type) => type !== gone))
    } else if (id) {
      await save(env, wishes.filter((wish) => wish.id !== id), ownTypes(types))
    }
  },

  folder(input, env) {
    return move(env)
  },
}
