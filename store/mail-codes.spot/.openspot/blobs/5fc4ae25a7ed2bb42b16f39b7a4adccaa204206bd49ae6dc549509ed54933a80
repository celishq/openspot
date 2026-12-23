// Mail Codes: finds the sign-in code of each email that comes to a channel, and shows it to copy. It keeps a code for
// ten minutes, by the id of its message, and never the email.

const codesKey = "codes"

/** How long a code stays, and how long a forward of Gmail waits for you, in seconds. */
const codeTime = 600
const confirmTime = 86_400

/** The most codes that wait at once. */
const limit = 10

/** The most characters of an email and of its subject that can hold a code. */
const readLength = 20_000
const subjectLength = 500

// Code

/** The words that name a sign-in code, in the languages that senders write most. */
const codeWords = /(?<![\p{L}\p{N}])(?:one[- ]?time|otp|pin|pass ?code|pass ?word|verification|security code|access code|login code|codes?|token|2fa|код\p{L}*|парол\p{L}*|c[oó]digos?|codice|kod\p{L}*|kód\p{L}*|kode|koodi|sicherheitscode|\p{L}*code|κωδικ\p{L}*)(?![\p{L}\p{N}])|验证码|驗證碼|校验码|認証コード|確認コード|コード|인증|코드/giu

/** The words before a value that make it something else than a sign-in code. */
const otherWords = /(?:promo\p{L}*|discount|coupon|voucher|referral|gift|zip|postal|post|area|country|error|status|source|qr|bar|order|invoice|booking|ticket|case|ref(?:erence)?|account|card|customer|member|tracking|flight|промо\p{L}*|скидк\p{L}*|заказ\p{L}*|сч[её]т\p{L}*|накладн\p{L}*|bestell\p{L}*|rechnung\p{L}*|pedido|commande|facture)[\s\p{L}-]{0,12}[:#№]?\s*(?:is\s+)?[#№]?\s*$/iu

/** A value that can be a code: digits, in one group or in two of three or four, or capitals with digits. */
const values = /(?<![\p{L}\p{N}$€£¥₽₴#№@&=_+/\\]|[\p{N}][.,:/-]|\p{N}{3}[ \u00a0])(?:\d{4}[ \u00a0-]\d{4}|\d{3}[ \u00a0-]\d{3}|\d{4,8}|(?=[A-Z-]*\d)[A-Z0-9]{4,8}|(?=[A-Z0-9]*[A-Z])[A-Z0-9]{3,4}-[A-Z0-9]{3,4})(?![\p{L}\p{N}%$€£¥₽₴@_/\\]|[ \u00a0]?(?:€|£|₽|₴|USD|EUR|UAH|RUB|руб|грн)|[.,:/-]\p{N}|-\p{L}|[ \u00a0-]\d{3})/gu

/** The most characters between a code and the word that names it. */
const reach = 160

/** How far apart two spans of a text are, in characters. */
function gap(one, other) {
  return Math.max(0, one.start - other.end, other.start - one.end)
}

/** Each span of `text` that fits `form`, with its words. */
function spans(text, form) {
  return [...text.matchAll(form)].map((match) => ({ words: match[0], start: match.index, end: match.index + match[0].length }))
}

/** How well a value fits as the code of a text, or nothing when it is something else. */
function fit(text, value, names) {
  const line = text.slice(text.lastIndexOf("\n", value.start - 1) + 1, value.start)
  const rest = text.slice(value.end).split("\n", 1)[0]
  if (otherWords.test(line.slice(-40))) return
  const near = Math.min(...names.map((name) => gap(value, name)))
  if (!(near <= reach)) return
  const isAlone = !line.trim() && !rest.trim()
  if (/^(?:19|20)\d\d$/.test(value.words) && near > 4 && !isAlone) return
  const digits = value.words.replace(/\D/g, "").length
  return reach - near + (isAlone ? 120 : 0) + (digits === 6 ? 40 : 0) + (/[A-Z]/.test(value.words) ? 0 : 30)
}

/** The sign-in code of an email, as its sender wrote it, or nothing. Links and addresses hold none. */
function codeOf(subject, body) {
  const text = `${subject}\n\n${body}`.replace(/(?:https?:\/\/|www\.)\S+|[^\s@]{1,64}@[^\s@]{1,255}\.\S+/gi, (words) => " ".repeat(words.length))
  const names = spans(text, codeWords).filter((name) => !otherWords.test(`${text.slice(Math.max(0, name.start - 20), name.start).split("\n").at(-1)}`))
  const found = spans(text, values).map((value) => ({ ...value, fit: fit(text, value, names) })).filter((value) => value.fit !== undefined)
  const best = found.sort((one, other) => other.fit - one.fit)[0]
  return best && !isReset(subject, text, best) ? best.words : undefined
}

const password = String.raw`(?:pass ?word|passwor[dt]|kennwort|contraseñ|mot de passe|senha|парол|hasł)\p{L}{0,12}`
const change = String.raw`(?:reset|chang|recover|restor|forgot|zurücksetz|zurückzusetz|vergess|restablec|recuper|cambi|olvid|réinitialis|oubli|reimpost|redefin|resetow|сбро|восстан|відновл|скид|смен|змін)\p{L}{0,12}`

/** The words that name a password reset, whose code opens more than one sign-in. */
const resetWords = new RegExp(`(?<!\\p{L})(?:${change}(?:\\s+[^\\s.!?]{1,30}){0,3}\\s+${password}|${password}(?:\\s+[^\\s.!?]{1,30}){0,3}\\s+${change})`, "iu")

/** Whether a code is for a password reset, by the subject, the words before the code and the rest of its sentence. */
function isReset(subject, text, code) {
  const rest = text.slice(code.end, code.end + reach).split(/[.!?\n]/, 1)[0]
  return resetWords.test(subject) || resetWords.test(text.slice(Math.max(0, code.start - 2 * reach), code.end) + rest)
}

/** The page where Gmail asks to confirm a forward, in the email that it sends to the new address. */
const confirmLink = /https:\/\/mail(?:-settings)?\.google\.com\/mail\/vf-[\w%-]+/
const confirmSender = "forwarding-noreply@google.com"

/** The site of an address, such as `cloudflare.com` of `noreply@notify.cloudflare.com`. */
function siteOf(address) {
  const parts = address.split("@").pop().toLowerCase().split(".")
  const isShort = parts.length > 2 && parts.at(-1).length === 2 && parts.at(-2).length <= 3
  return parts.slice(isShort ? -3 : -2).join(".")
}

/** What a message brings: a code, a forward to confirm, or nothing. */
function found(input) {
  const text = (input["openspot.value"] || "").slice(0, readLength)
  const subject = (input["openspot.subject"] || "").slice(0, subjectLength)
  const from = input["openspot.from"] || ""
  if (from.toLowerCase() === confirmSender) {
    const link = text.match(confirmLink)?.[0]
    return link && { link, from: text.match(/[^\s@]{1,64}@[^\s@]{1,255}\.\w+/)?.[0] || "Gmail", lasts: confirmTime }
  }
  const code = codeOf(subject, text)
  return code && { code, from: from ? siteOf(from) : input["openspot.channel"], lasts: codeTime }
}

// Kept codes

let lastChange = Promise.resolve()

/** The codes that still wait, the newest first. */
async function waiting(env) {
  const kept = (await env.cache.get(codesKey).catch(() => null))?.value
  return kept ? JSON.parse(kept).filter((one) => one.due > Date.now()) : []
}

/** Keeps the codes as `change` gives them, after the change before it, so that none is lost. */
function changeCodes(env, change) {
  lastChange = lastChange.catch(() => {}).then(async () => env.cache.set(codesKey, JSON.stringify(change(await waiting(env)))))
  return lastChange
}

/** The code that an item, a notification or the button of the card names. */
async function named(input, env) {
  const id = input["openspot.item"].replace(/\.press$/, "")
  return (await waiting(env)).find((one) => one.id === id)
}

// Frame

/** A code with a gap in its middle, which is easier to read, such as `482 913`. */
function spaced(code) {
  return /^\d{6}$/.test(code) ? `${code.slice(0, 3)} ${code.slice(3)}` : code
}

/** How long ago a code came. */
function ago(ms) {
  const minutes = Math.max(0, Math.floor(ms / 60000))
  return minutes < 1 ? "just now" : `${minutes} min ago`
}

/** The row of a code, or of a forward to confirm. */
function row(one, now) {
  if (one.link) return { item: one.id, icon: "envelope", title: "Confirm in Gmail", detail: one.from, action: "confirm" }
  return { item: one.id, icon: "key", title: spaced(one.code), detail: `${one.from} · ${ago(now - one.at)}`, action: "copy" }
}

/** The newest code on the card, with the button that copies it, or the forward to confirm. */
function face(one, now) {
  const { title, detail, action } = row(one, now)
  return { box: "newest", class: "sheet:hidden flex-row items-center justify-between gap-2", children: [
    { box: "words", class: "grow", children: [
      { text: "title", class: `${one.link ? "font-title font-semibold" : "font-heading font-semibold tabular-nums"} truncate`, value: title },
      { text: "detail", class: "font-detail text-secondary truncate", value: detail },
    ] },
    { button: `${one.id}.press`, class: "bg-accent shrink-0", title: one.link ? "Open" : "Copy", shortcut: "cmd+return", action },
  ] }
}

/** What Mail Codes does and how to start, on the sheet. The card takes no room then, except before there is a channel. */
function guide(hasChannel) {
  return [{ frame: "", title: hasChannel ? undefined : "Get codes from email", detail: hasChannel ? undefined : "Add a channel to start" }, { box: "guide", role: "guide", class: "card:hidden", title: "Codes come to you", children: [
    { item: "forward", icon: "envelope", title: hasChannel ? "Forward sign-in emails to your channel's address" : "Add a channel, then forward sign-in emails to it" },
    { item: "copy", icon: "doc.on.doc", title: "Click the notification to copy the code" },
    { item: "erase", icon: "clock", title: "Each code goes after 10 minutes" },
    { button: "settings", class: "bg-accent", title: hasChannel ? "Copy the Address…" : "Add a Channel…", shortcut: "cmd+return", action: `app settings --at ${hasChannel ? "channels" : "spot/mail-codes"}`, close: "false" },
  ] }]
}

/** The codes that wait, or the guide when there is none. */
function frame(codes, hasChannel, now) {
  if (!codes.length) return guide(hasChannel)
  return [{ frame: "", detail: codes.length > 1 ? `${codes.length} waiting` : undefined }, face(codes[0], now), { box: "codes", role: "list", class: "card:hidden", recents: "false" }, ...codes.map((one) => ({ ...row(one, now), parent: "codes" }))]
}

export default {
  async show(_, env) {
    return frame(await waiting(env), Boolean(env.settings.channels?.length), Date.now())
  },
  /** Keeps the code of an email that came in the last ten minutes, and shows it. */
  async "openspot.channel.message"(input, env) {
    const one = found(input)
    const at = Date.parse(input["openspot.sent"]) || Date.now()
    if (!one || at + one.lasts * 1000 <= Date.now()) return
    const id = input["openspot.message"]
    const due = at + one.lasts * 1000
    const isNew = !(await waiting(env)).some((other) => other.id === id)
    await changeCodes(env, (codes) => [{ ...one, id, at, due }, ...codes.filter((other) => other.id !== id)].slice(0, limit))
    await env.timer.add(new Date(Math.ceil(due / 1000) * 1000).toISOString().replace(".000Z", "Z"), "erase")
    if (!isNew) return
    if (one.link) return env.notify("Gmail asks to confirm a forward", { detail: `${one.from}. Click to open the page.`, action: "confirm", item: id, id, timeout: "1m" })
    await env.notify(spaced(one.code), { detail: `${one.from}. Click to copy.`, action: "copy", item: id, id, timeout: "1m" })
  },
  /** Drops the code of an email that its sender took back. */
  async "openspot.channel.remove"(input, env) {
    await changeCodes(env, (codes) => codes.filter((one) => one.id !== input["openspot.message"]))
  },
  async copy(input, env) {
    const one = await named(input, env)
    if (!one?.code) return env.notify("The code is over 10 minutes old, so it's gone.")
    await env.clipboard.copy(undefined, { secret: true, stdin: /^[\d \u00a0]+$/.test(one.code) ? one.code.replace(/\D/g, "") : one.code })
    await env.notify("Copied.", { id: one.id })
  },
  async confirm(input, env) {
    const one = await named(input, env)
    if (!one?.link) return env.notify("The request of Gmail is gone. Add the address in Gmail again.")
    await env.browser.open(one.link)
    await changeCodes(env, (codes) => codes.filter((other) => other.id !== one.id))
  },
  /** Erases each code whose time ran out. */
  async erase(_, env) {
    await changeCodes(env, (codes) => codes)
  },
}
