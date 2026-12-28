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

/** The text of a file, or nothing when it is missing. A file that is there and cannot be read fails, so no list is
 * written over it. */
async function textOf(path, env) {
  return env.file.read(path).catch((error) => {
    if (error.cause === 1) return ""
    throw error
  })
}

async function readBook(env) {
  return textOf(book(env), env)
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

/** Changes the kept wishes and your own types with `act`, which gives both as they are to be.
 * Each change waits for the one before it, so two quick changes lose nothing. It gives whether the list was kept. */
function change(env, act) {
  return openspot.inTurn(async () => {
    const { wishes, types } = parse(await readBook(env))
    const next = act(wishes, ownTypes(types))
    return save(env, next.wishes, next.own)
  })
}

async function save(env, wishes, own) {
  const kept = await env.file.write(book(env), { stdin: write(wishes, own) }).then(() => true, () => false)
  if (kept) return true
  await env.notify(`Wishes can't write Wishes.md in ${clean(env.settings.folder) || "its folder"}. Choose another folder under Keep in, in its Settings.`)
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

async function list(env) {
  const { wishes, types } = parse(await readBook(env))
  const group = env.settings.group === "Price" ? "Price" : "Type"
  const blocks = [{ frame: "", detail: wishes.length === 1 ? "1 wish" : wishes.length > 1 ? `${wishes.length} wishes` : undefined }]
  blocks.push({ field: "search", variant: "search", placeholder: "Search wishes" })
  const items = []
  let section = null, sections = 0, box = null
  for (const { section: name, wish } of arrange(wishes, group)) {
    if (name !== section) {
      section = name
      box = { box: `s${++sections}`, children: [] }
      items.push({ text: `${box.box}-head`, class: "font-section", value: name }, box)
    }
    const type = wish.type || "Other"
    const picture = /^https:\/\//.test(wish.picture) ? wish.picture : icons[type] || "gift"
    const words = detail(wish, group)
    const children = wish.link ? [{ button: "press", title: "Open in Browser" }] : []
    if (/^https:\/\//.test(wish.picture)) {
      children.push({ box: `p${wish.id}`, role: "peek", class: "flex-col gap-inner", children: [
        { picture: `i${wish.id}`, value: wish.picture, class: "size-32 rounded-inner" },
        { text: `n${wish.id}`, title: wish.title, class: "font-title" },
        { text: `d${wish.id}`, title: words },
      ] })
    }
    box.children.push({
      item: wish.id, title: wish.title, detail: words, icon: picture, url: wish.link || undefined, "data.url": wish.link || undefined,
      keywords: [shop(wish.link), type], selected: sections === 1 && !box.children.length, children,
    })
  }
  if (ownTypes(types).length) {
    items.push({ item: "types", title: "Your types", detail: "The types you added, to delete", icon: "tag", pin: "bottom", action: "route push types", hides: ["edit", "remove"] })
  }
  items.push(
    {
      item: "share", title: "Share list", detail: `Copies your wishes as text, ${group === "Price" ? "by price range" : "by type"}`,
      icon: "square.and.arrow.up", pin: "bottom", hides: ["edit", "remove"], children: [{ button: "press", title: "Copy List" }],
    },
    { button: "remove", title: "Remove", icon: "trash", shortcut: "cmd+backspace", confirm: "Removing the wish.", close: "false" },
    { button: "edit", title: "Edit", icon: "pencil", shortcut: "cmd+e", close: "false" },
    { button: "new", title: "Add wish", icon: "plus.circle.fill", shortcut: "cmd+n", scope: "spot", close: "false", placeholder: "Paste a product link" },
  )
  blocks.push({ box: "items", role: "list", recents: "false", hotkeys: "true", new: "new", children: items })
  return blocks
}

/** Your types, the page of the types you added, where ⌘⌫ deletes one. */
async function typesPage(env) {
  const types = ownTypes(parse(await readBook(env)).types).map((type) => ({ item: typeID(type), title: type, icon: "tag" }))
  const remove = { button: "remove", title: "Delete Type", icon: "trash", shortcut: "cmd+backspace", confirm: "Deleting the type.", close: "false" }
  return [{ frame: "" }, { box: "items", role: "list", recents: "false", children: [...types, remove] }]
}

/** What the page of a link gives: from the web, or else from a tab of the same link open in a browser. */
/** The type of a wish, from the words of its page's title and kind and of its link. */
function typeOf(page, link) {
  const words = [page.title, page.kind, link].filter(Boolean).join(" ")
  const type = kinds.find(([, pattern]) => pattern.test(words))?.[0] ?? "Other"
  return type === "Gadgets" && /kindle edition/i.test(words) ? "Books" : type
}

const agent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"
const named = { amp: "&", quot: "\"", apos: "'", lt: "<", gt: ">", nbsp: " ", ndash: "–", mdash: "—" }
const glyph = (code) => { try { return String.fromCodePoint(code) } catch { return "" } }

/** Text with its HTML entities and \u escapes read, and its spaces folded. */
function plain(text) {
  return String(text ?? "")
    .replace(/&#x([0-9a-f]+);/gi, (_, code) => glyph(parseInt(code, 16)))
    .replace(/&#(\d+);/g, (_, code) => glyph(Number(code)))
    .replace(/&(\w+);/g, (whole, name) => named[name.toLowerCase()] ?? whole)
    .replace(/\\u([0-9a-f]{4})/gi, (_, code) => glyph(parseInt(code, 16)))
    .replace(/\\\//g, "/")
    .replace(/[\x00-\x1f\x7f]+/g, " ").replace(/\s+/g, " ").trim()
}

const all = (pattern, text) => [...String(text).matchAll(pattern)].map((match) => match[1])

function metaOf(html) {
  const found = {}
  for (const tag of all(/<meta\b([^>]*)>/gis, html)) {
    const attributes = {}
    for (const [, name, double, single, bare] of tag.matchAll(/([\w:-]+)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s"'>]+))/g)) {
      attributes[name.toLowerCase()] = double ?? single ?? bare ?? ""
    }
    const key = (attributes.property ?? attributes.name ?? attributes.itemprop ?? "").toLowerCase()
    if (key && attributes.content && found[key] === undefined) found[key] = attributes.content
  }
  return found
}

function shownImage(html) {
  let firstLarge
  for (const tag of all(/<img\b([^>]*)>/gis, html)) {
    let source = (tag.match(/\b(?:data-src|data-original|data-lazy-src|src)\s*=\s*["']([^"']+)["']/i) || [])[1]
    if (!source || /^data:/i.test(source)) source = (tag.match(/\bsrcset\s*=\s*["']\s*([^\s"',]+)/i) || [])[1]
    if (!source || /^data:/i.test(source)) continue
    if (/logo|icon|sprite|pixel|spacer|avatar|badge|flag|payment|banner|\.svg(?:$|\?)/i.test(source) || /\b(?:class|id|alt)\s*=\s*["'][^"']*(?:logo|icon|avatar|banner)/i.test(tag)) continue
    const width = Number((tag.match(/\bwidth\s*=\s*["']?(\d+)/i) || [])[1] || NaN)
    if (width < 120) continue
    if (/itemprop\s*=\s*["']image|(?:class|id)\s*=\s*["'][^"']*(?:product|gallery|cover|zoom|main-?image|primary)/i.test(tag)) return source
    if (firstLarge === undefined && (/\.(?:jpe?g|png|webp|avif)(?:$|\?)/i.test(source) || width >= 200)) firstLarge = source
  }
  return firstLarge
}

function absolute(image, url) {
  const origin = (url.match(/^(https?:\/\/[^/?#]+)/) || [])[1]
  if (image.startsWith("//")) image = "https:" + image
  if (image && !/^(?:https?:)?\//.test(image) && origin) {
    let path = ((url.match(/^https?:\/\/[^/?#]+(\/[^?#]*\/)/) || [])[1] || "/") + image
    while (/\/(?!\.\.\/)[^/]+\/\.\.\//.test(path)) path = path.replace(/\/(?!\.\.\/)[^/]+\/\.\.\//, "/")
    image = path.replace(/\/\.\//g, "/").replace(/^\/(?:\.\.\/)+/, "/")
  }
  if (image.startsWith("/")) image = (origin || "") + image
  if (image.startsWith("http://")) image = "https://" + image.slice(7)
  return /^https:\/\/\S+$/.test(image) ? image : ""
}

function slug(url) {
  let best = ""
  for (const part of ((url.match(/^https?:\/\/[^/?#]+([^?#]*)/) || [])[1] || "").split("/")) {
    let piece = part.replace(/\.(html?|php|aspx?)$/i, "")
    try { piece = decodeURIComponent(piece) } catch {}
    if (/[-_]/.test(piece) && /\p{L}{3}/u.test(piece) && piece.length > best.length) best = piece
  }
  best = best.replace(/[-_]+/g, " ")
  if (/\p{L}{3}.*\s/u.test(best)) best = best.replace(/(?:\s+[a-z]*\d\w*)+$/i, "")
  best = best.trim()
  return best.slice(0, 1).toUpperCase() + best.slice(1)
}

function kindOf(html, ld, meta, category) {
  const list = (ld.match(/("BreadcrumbList".*?\])/s) || [])[1]
  let crumbs = list ? all(/"name"\s*:\s*"([^"]*)"/g, list).join(" ") : ""
  for (const trail of all(/<(?:nav|ol|ul|div)\b[^>]*(?:class|itemtype|id|aria-label)\s*=\s*["'][^"']*breadcrumb[^"']*["'][^>]*>(.{0,3000}?)<\/(?:nav|ol|ul)>/gis, html)) {
    crumbs += " " + plain(trail.replace(/<[^>]+>/g, " "))
  }
  const skipped = ["BreadcrumbList", "ListItem", "Offer", "AggregateOffer", "Organization", "WebSite", "WebPage", "Brand", "ImageObject"]
  const types = all(/"@type"\s*:\s*"(\w+)"/g, ld).filter((type) => !skipped.includes(type))
  const text = html.replace(/<script\b.*?<\/script>/gis, "").replace(/<[^>]+>/g, " ")
  const cues = new Set(all(/(?<![\p{L}\p{N}_])(isbn|кількість сторінок|количество страниц|number of pages|print length|видавництво|издательство|перекладач|переводчик|палітурка|переплет)(?![\p{L}\p{N}_])/giu, text).map((cue) => cue.toLowerCase()))
  const book = cues.size >= 2 || /\bisbn\b[^0-9]{0,20}97[89]/i.test(text) ? ["Book"] : []
  const seen = new Set()
  const kind = [meta["og:type"] || "", ...types, category, plain(crumbs), ...book].map((piece) => piece.trim())
    .filter((piece) => piece && !seen.has(piece.toLowerCase()) && seen.add(piece.toLowerCase())).join(" ")
  return kind.slice(0, 200)
}

/** What a product page shows: its title, price, currency, picture and kind, and read=false when it hid from Wishes. */
function pageOf(html, url) {
  const meta = metaOf(html)
  const ld = all(/<script[^>]*application\/ld\+json[^>]*>(.*?)<\/script>/gis, html).join("\n")
  const fromLD = (key, form) => (ld.match(new RegExp(`"${key}"\\s*:\\s*${form}`, "is")) || [])[1]

  let title = plain(meta["og:title"] ?? meta["twitter:title"] ?? (html.match(/<title[^>]*>(.*?)<\/title>/is) || [])[1] ?? "")
  title = title.replace(/^Amazon\.[a-z.]+\s*:\s*/i, "")
  title = (title.match(/^(.{8,}?)\s+[|–—]\s+\S.*$/s) || [, title])[1]
  title = (title.match(/^(.{8,}?)\s+[-|–—]\s+(?:купити|купить|buy|shop|kaufen|kup|acheter|comprar|ціна|цена|price|замовити|заказать)(?![\p{L}\p{N}_]).*$/isu) || [, title])[1]
  const blocked = /^(just a moment|access denied|robot check|attention required|are you a human|pardon our interruption|403 forbidden|page not found|error)\b/i.test(title)
  if (blocked || (!/\s/.test(title) && /^[\w-]+\.[a-z.]+$/i.test(title))) title = ""
  const read = title ? "true" : "false"
  if (!title) title = slug(url)
  if ([...title].length > 118) title = [...title].slice(0, 117).join("") + "…"

  const core = (html.match(/id="(?:corePrice[^"]*|apex_desktop[^"]*|price_inside_buybox|priceblock_ourprice)"([\s\S]{0,4000})/) || [])[1] || ""
  const amazonParts = core.match(/a-price-symbol">([^<]*)<.*?a-price-whole">([\d.,]+)<.*?a-price-fraction">(\d+)/s)
  const amazon = amazonParts ? plain(`${amazonParts[1]}${amazonParts[2]}.${amazonParts[3]}`) : undefined
  let shown = /^https?:\/\/[^/]*amazon\./.test(url) ? undefined : (html.match(/class=["'][^"']*price[^"']*["'][^>]*>\s*([^<]{0,12}\d[^<]{0,12})</i) || [])[1]
  if (shown !== undefined) shown = plain(shown)
  if (shown && !priced(shown).currency) shown = undefined
  const tagged = (html.match(/itemprop=["']price["'][^>]*content=["']([^"']+)/i) || [])[1]
  const prices = [meta["product:price:amount"], meta["og:price:amount"], meta.price, tagged, fromLD("price", `"?([\\d.,]+)`), fromLD("lowPrice", `"?([\\d.,]+)`), amazon, shown]
  const price = prices.map((one) => one === undefined ? "" : priced(one).price).find(Boolean) || ""
  const currencies = [meta["product:price:currency"], meta["og:price:currency"], meta.pricecurrency, fromLD("priceCurrency", `"([A-Za-z]{3})"`), amazon, shown]
  const currency = price ? currencies.map((one) => one === undefined ? "" : priced(one).currency).find(Boolean) || "" : ""

  const image = meta["og:image:secure_url"] ?? meta["og:image"] ?? meta["twitter:image"] ?? meta["twitter:image:src"]
    ?? fromLD("image", `\\[?\\s*"([^"]+)"`) ?? fromLD("image", `\\{[^}]*?"url"\\s*:\\s*"([^"]+)"`)
    ?? (html.match(/data-old-hires="(https:[^"]+)"/) || [])[1] ?? (html.match(/"hiRes":"(https:[^"]+)"/) || [])[1]
    ?? shownImage(html) ?? ""
  const picture = absolute(plain(image), url)
  const kind = kindOf(html, ld, meta, plain(fromLD("category", `"([^"]*)"`)))
  return Object.fromEntries(Object.entries({ title, price, currency, picture, kind, read }).filter(([, value]) => value))
}

/** The page of a link, fetched. A shop that hides from programs leaves the form for you to fill. */
async function readPage(link, env) {
  let page = {}
  try {
    const answer = await env.fetch(link, { headers: { "User-Agent": agent, Accept: "text/html,application/xhtml+xml", "Accept-Language": "en-US,en;q=0.9" } })
    page = pageOf(await answer.text(), answer.url || link)
  } catch {}
  if (page.read === "true") return page
  return { title: page.title || "", read: "false" }
}

/** The form of a wish, for a new one and an edit alike. */
async function wishForm(title, wish, env, page = {}) {
  const type = wish.type || "Other"
  const blocks = [{ form: title === "New wish" ? "save" : "update", title }]
  blocks.push({ field: "link", title: "Link", placeholder: "A product link, if it has one", value: wish.link || "" })
  blocks.push({
    field: "name", title: "Name", required: "true", placeholder: "What it is", value: wish.title || undefined,
    ...(page.read === "false" && wish.link ? { detail: "From the link: the shop hides its page. Open it in your browser, then try again.", color: "warn" } : {}),
  })
  const price = { field: "price", title: "Price" }
  if (wish.price) price.value = wish.price + (wish.currency ? " " + wish.currency : "")
  else {
    const guess = region(wish.link, env)
    price.placeholder = "Such as 250" + (guess ? " " + guess : "")
    if (page.app && !page.picture) Object.assign(price, { detail: `To read the price, turn on Allow JavaScript from Apple Events in ${page.app}.`, color: "warn" })
    else if (page.read === "true") price.detail = "The page shows no price."
  }
  blocks.push(price)
  blocks.push({ field: "notes", title: "Notes", placeholder: "Such as size M or a colour", value: wish.notes || undefined })
  const { types } = parse(await readBook(env))
  const options = [...new Set([...builtin, ...ownTypes(types), type])].map((one) => ({ option: typeID(one), title: one }))
  blocks.push({ field: "type", type: "choice", title: "Type", value: typeID(type), children: [...options, { option: "new", title: "Add type…", icon: "plus" }] })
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
  const kept = await change(env, (wishes, own) => {
    const at = wishes.findIndex((one) => one.id === id)
    if (at >= 0) wishes[at] = wish
    else wishes.push(wish)
    return { wishes, own }
  })
  await env.cache.set("draft", "")
  if (!kept) return null
  return idOf(link, wish.title)
}

/** Add type…, an option of Type: on Save, the wish waits while a form of one field asks for the new type, and its
 * answer brings the wish back with it chosen. It gives the form to show, or nothing when the call was neither. */
async function retype(id, title, input, env) {
  if (input.type === "new") {
    await env.cache.set("draft", JSON.stringify({ id, link: clean(input.link), name: clean(input.name), price: clean(input.price), picture: clean(input.picture), notes: clean(input.notes) }))
    return [{ form: id === "add" ? "save" : "update", title: "New type" }, { field: "newtype", title: "Name", placeholder: "Such as Plants", required: "true" }]
  }
  const added = clean(input.newtype)
  let draft = null
  try { draft = JSON.parse((await env.cache.get("draft"))?.value || "null") } catch {}
  if (!added || !draft || draft.id !== id) return null
  await change(env, (wishes, own) => ({ wishes, own: ownTypes([...new Set([...own, added])]) }))
  const { price, currency } = priced(draft.price)
  return wishForm(title, { link: draft.link, title: draft.name, price, currency, type: added, picture: draft.picture, notes: draft.notes }, env)
}

/** Add wish on a search that finds nothing: the form filled from the page of the link, or with the words as its name.
 * A link you have is selected in the list. */
async function addFound(text, env) {
  const link = untrack(linkIn(text))
  const there = link && parse(await readBook(env)).wishes.find((wish) => wish.link === link)
  if (there) return env.select(there.id)
  await env.route.push(`add/${text}`, { title: "New wish" })
}

/** New wish: one field for a link or a name. */
function linkForm() {
  const head = { form: "save", title: "New wish", wait: "Reading the page" }
  return [head, { field: "link", title: "Link or name", placeholder: "Paste a product link, or type what it is", required: "true" }]
}

/** After a save: the page of the form goes back to the list, and a sheet opened on an attachment's link closes. */
async function leave(input, env) {
  if (input["openspot.route"]) await env.route.back()
  else if (!input["openspot.item"]) await env.route.close()
}

async function add(input, env) {
  const asked = await retype("add", "New wish", input, env)
  if (asked) return asked
  const typed = clean(input.link) || clean(input["openspot.item.data.url"]) || clean(input.url) || clean(input.text)
  const link = untrack(linkIn(typed))
  const name = clean(input.name)
  if (!link && name) {
    if (await keep(`w${Date.now()}`, input, env, "")) await leave(input, env)
    return
  }
  if (!link && typed) return wishForm("New wish", { title: typed }, env)
  const { wishes } = parse(await readBook(env))
  const there = wishes.find((wish) => wish.link === link)
  if (there) {
    await env.select(there.id)
    await env.notify("This link is already in your wishes.")
    return
  }
  let cached = null
  try { cached = JSON.parse((await env.cache.get("page"))?.value || "null") } catch {}
  if (!name) {
    const page = cached?.link === link && cached.page?.read === "true" ? cached.page : await readPage(link, env)
    await env.cache.set("page", JSON.stringify({ link, page }))
    return wishForm("New wish", { link, title: page.title, price: page.price, currency: page.currency, type: typeOf(page, link), picture: page.picture }, env, page)
  }
  const kept = await keep(`w${Date.now()}`, input, env, cached?.page?.currency || "")
  await env.cache.set("page", "")
  if (!kept) return
  await env.select(kept)
  await leave(input, env)
}

/** The form of a wish that is there. A wish that lacks its picture or its price reads its page again for them. */
async function edit(id, input, env) {
  const asked = await retype(id, "Edit wish", input, env)
  if (asked) return asked
  const wish = parse(await readBook(env)).wishes.find((one) => one.id === id)
  if (!wish) return
  if (clean(input.name)) {
    const kept = await keep(id, input, env, wish.currency)
    if (!kept) return
    await env.select(kept)
    await leave(input, env)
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
  for (const { section: name, wish } of arrange(parse(await readBook(env)).wishes, group)) {
    if (name !== section) { section = name; text += `\n${name}\n` }
    text += `• ${wish.title}${wish.price ? ` — ${money(wish.price, wish.currency)}` : ""}\n`
    if (wish.notes) text += `  Note: ${wish.notes}\n`
    if (wish.link) text += `  ${wish.link}\n`
  }
  await env.clipboard.copy(undefined, { stdin: text })
  await env.notify("Copied your list. Paste it into a message.")
}

/** Keep in, in the Settings of Wishes: asks for a folder and keeps the list there. A folder that holds a Wishes.md
 * already keeps its own list. Else the list moves into it, and the one it leaves goes to the Trash. */
async function move(env) {
  const picked = clean(await env.folder.pick())
  if (picked && picked !== clean(env.settings.folder)) await openspot.inTurn(() => moveTo(picked, env))
}

async function moveTo(picked, env) {
  const there = await textOf(picked + "/Wishes.md", env).catch(() => null)
  if (there === null) {
    await env.notify(`Wishes can't read Wishes.md in ${picked}.`)
    return
  }
  const text = await readBook(env)
  if (!there && text) {
    if (!(await env.file.write(picked + "/Wishes.md", { stdin: text + "\n" }).then(() => true, () => false))) {
      await env.notify(`Wishes can't write Wishes.md in ${picked}.`)
      return
    }
    await env.file.remove(book(env))
  }
  await env.setting.set("folder", picked)
  await env.notify(!there && text ? `Moved your list to ${picked}/Wishes.md.` : `Wishes now reads ${picked}/Wishes.md.`)
}

export default {
  async show(input, env) {
    const route = String(input["openspot.route"] ?? "")
    if (route === "types") return typesPage(env)
    if (route === "add") return linkForm()
    if (route.startsWith("add/")) return add({ text: route.slice(4) }, env)
    if (route.startsWith("edit/")) return edit(route.slice(5), {}, env)
    if (input.url && !parse(await readBook(env)).wishes.some((wish) => wish.link === untrack(linkIn(clean(input.url))))) return add(input, env)
    return list(env)
  },

  async press(input, env) {
    if (input["openspot.item"] === "add" || (!input["openspot.item"] && input.url)) return add(input, env)
    if (input["openspot.item"] === "share") return share(env)
    const link = input["openspot.item.data.url"] || parse(await readBook(env)).wishes.find((wish) => wish.id === input["openspot.item"])?.link
    if (link) await env.browser.open(link)
  },

  async new(input, env) {
    const text = clean(input.link)
    if (text) return addFound(text, env)
    await env.route.push("add", { title: "New wish" })
  },

  async edit(input, env) {
    await env.route.push(`edit/${input["openspot.item"]}`, { title: "Edit wish" })
  },

  wish(input, env) {
    return add(input, env)
  },

  save(input, env) {
    return add(input, env)
  },

  update(input, env) {
    return edit(String(input["openspot.route"] ?? "").replace(/^edit\//, ""), input, env)
  },

  search(input) {
    const link = clean(input["openspot.query"])
    if (!/^https?:\/\//.test(link)) return []
    return [{ item: "add", title: "Add to Wishes", icon: "gift", close: "false", wait: "Reading the page", detail: link, url: link, "data.url": link, children: [{ button: "press", title: "Add Wish" }] }]
  },

  async remove(input, env) {
    const id = String(input["openspot.item"] ?? "")
    if (id.startsWith("t")) {
      const gone = unhex(id.slice(1))
      await change(env, (wishes, own) => ({ wishes: wishes.map((wish) => (wish.type === gone ? { ...wish, type: "Other" } : wish)), own: own.filter((type) => type !== gone) }))
    } else if (id) {
      await change(env, (wishes, own) => ({ wishes: wishes.filter((wish) => wish.id !== id), own }))
    }
  },

  folder(input, env) {
    return move(env)
  },

  "openspot.setting.change"(input, env) {
    if (input["openspot.name"] === "folder") return move(env)
  },
}
