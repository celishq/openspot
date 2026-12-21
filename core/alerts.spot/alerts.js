/** The alerts that programs add with `openspot spot run alerts add`, and that spots that bind Alerts add with
 * `alerts.add`. An add that asks keeps its call open until the alert ends, then answers with the button and the fields,
 * or ends with exit code 4 when closed and 5 when its time ran out. An ask from this Mac shows only while its call
 * waits, so it leaves when Openspot quits, and its sender adds it again. Alerts keeps each other alert in its cache until it ends,
 * keeps each answer for `answer` to read, and emits `answered`. The card shows a page for each alert, an ask before a
 * tell, and takes no room when none waits. A page that asks is a head line of its sender, after its icon when it sends
 * one, and its time in a pill, then its question and its buttons, or the sender's own view under the head line. An
 * alert that names no sender shows its question or title on the head line, beside its time. A tell alone is its head
 * line and its title, with a ✕.
 * ⌘ Return presses the main button and ⌫ the other one, or the ✕ of an alert that only tells, and Return opens the sheet. On an alert with a form,
 * ⌘ Return opens the alert's own page, whose fields keep what you type and whose main button answers with them. The sheet lists the asks, then the tells, each with its time; Return on one opens its page, and the buttons of
 * the selected one show at the sheet's foot; with none, it shows an example and the ways to send one. An alert that arrives while the card is off the panel shows a notification, whose click opens
 * the sheet, and the Timeline keeps each alert and how it ended. Its Settings list the senders of your account, which
 * send alerts from anywhere: + names one and shows its command once, − or ⌘⌫ removes one, and each has a Notify switch. */

// Alerts

/** The cache key of the alerts that wait, in the order the card shows them. */
const alertsKey = "alerts"

/** The cache key of the answer of each alert that ended, by its id. */
const answersKey = "answers"

/** The cache key of what you typed in the fields of each alert, by its card id. */
const draftsKey = "drafts"

/** The most alerts that wait at once, and the most answers kept. */
const limit = 20

/** How long an ask and a tell stay without a timeout, and the longest timeout, in seconds. */
const askTime = 3600
const tellTime = 86400
const longest = 86400

/** The most buttons of an alert. */
const buttonLimit = 3

/** The words of a button that dismisses an alert that only tells. */
const dismissTitle = "Dismiss"

/** The seconds of each unit of a timeout. */
const units = { s: 1, m: 60, h: 3600, d: 86400 }

/** The calls of `add` that wait for the answer of an alert, by its id. */
const callers = new Map()

/** The exit code of a call that waits for an alert that was closed, and of one whose time ran out. */
const closedCode = 4
const timeoutCode = 5

/** A value kept in the spot's cache, or the fallback. */
async function kept(env, key, fallback) {
  const text = (await env.cache.get(key).catch(() => null))?.value
  try {
    return text ? JSON.parse(text) : fallback
  } catch {
    return fallback
  }
}

/** Keeps a value in the spot's cache. */
async function keep(env, key, value) {
  await env.cache.set(key, JSON.stringify(value))
}

/** The alerts that wait, without each ask from this Mac whose call has ended. */
async function keptAlerts(env) {
  return (await kept(env, alertsKey, [])).filter((alert) => alert.remote || !buttonsOf(alert).length || callers.has(alert.id))
}

/** The command that opens the link of an alert, the page of a spot or of a release in the Store. */
function openingOf(link) {
  const match = /^openspot:\/\/store\/([A-Za-z0-9][A-Za-z0-9_-]*)$/.exec(link)
  if (!match) throw new Error(`link takes openspot://store/<id>: ${link}`)
  return `store open ${match[1]}`
}

/** The seconds of a timeout, such as `90s`, `10m` or `2h`, up to a day. */
function secondsOf(text) {
  const match = /^([1-9][0-9]*)([smhd])$/.exec(text)
  const seconds = match ? Number(match[1]) * units[match[2]] : NaN
  if (!(seconds <= longest)) throw new Error(`timeout takes a time of up to 24 hours, such as 90s, 10m or 2h: ${text}`)
  return seconds
}

/** The buttons of an alert in order, each with its role: `main` for the last, `cancel` for the first, and `other`
 * for each between. */
function buttonsOf(alert) {
  const pressed = alert.view
    ? openspot.blocks(alert.view).filter((block) => block.button !== undefined).map((block) => ({ id: block.button, title: block.title || block.button }))
    : [["reject", alert.reject], ["approve", alert.approve]].filter(([, title]) => title).map(([id, title]) => ({ id, title }))
  return pressed.map((button, place) => ({ ...button, role: place === pressed.length - 1 ? "main" : place === 0 ? "cancel" : "other" }))
}

/** The keys of a button by its place and role: on the card `⌘` Return for the main one and ⌫ for the one that cancels
 * or dismisses, and elsewhere only `⌘` Return, for the main one or Dismiss. */
const shortcuts = {
  card: { main: "cmd+return", cancel: "backspace", dismiss: "backspace" },
  row: { main: "cmd+return", dismiss: "cmd+return" },
  page: { main: "cmd+return", dismiss: "cmd+return" },
}

/** The key of a button by its place and role, if it has one. */
function shortcutOf(role, place) {
  return shortcuts[place][role]
}

/** The card's id of an alert. */
function keyOf(alert) {
  return alert.remote ? `remote.${alert.remote}` : `local.${alert.id}`
}

/** An alert as the card and the sheet show it: its buttons, whether it waits, its seconds left and its time. */
function shown(alert, now) {
  const buttons = buttonsOf(alert)
  const one = { ...alert, item: keyOf(alert), buttons, waits: buttons.length > 0, left: Math.max(0, Math.ceil((alert.due - now) / 1000)) }
  return { ...one, time: timeOf(one, now), clock: clockOf(one, now) }
}

/** The alert that `add` was given, or why it can't show. */
function given(input) {
  const alert = Object.fromEntries(["title", "detail", "icon", "from", "approve", "reject", "form", "view", "link"].map((key) => [key, input[key] || undefined]))
  if (input.id !== undefined && !/^[A-Za-z0-9._-]{1,64}$/.test(input.id)) throw new Error(`An id takes 1 to 64 letters, digits, ., - or _: ${input.id}`)
  if (alert.view && (alert.approve || alert.reject)) throw new Error("A view holds its own buttons, such as a button=approve block, so leave out approve and reject.")
  if (alert.reject && !alert.approve) throw new Error("An alert with reject needs approve too.")
  if (alert.view && alert.link) throw new Error("A view is the whole card, so an alert with one takes no link.")
  if (alert.link) openingOf(alert.link)
  const buttons = buttonsOf(alert)
  if (buttons.length > buttonLimit) throw new Error(`An alert takes up to ${buttonLimit} buttons.`)
  if (alert.form && !buttons.length) throw new Error("An alert with a form needs approve, or a button in its view, which sends the answer.")
  return { alert, lasts: input.timeout ? secondsOf(input.timeout) : null }
}

/** A short random id for an alert that names none. */
function newID() {
  return Math.random().toString(36).slice(2, 10)
}

/** The alerts with an ask before each tell, with the alert put at its place. */
function placed(alerts, alert) {
  if (!buttonsOf(alert).length) return [...alerts, alert]
  const first = alerts.findIndex((one) => !buttonsOf(one).length)
  return first < 0 ? [...alerts, alert] : [...alerts.slice(0, first), alert, ...alerts.slice(first)]
}

/** The fields of an answer as lines of `name=value`. */
function fieldLines(fields) {
  return Object.entries(fields || {}).map(([name, value]) => `${name}=${value}`).join("\n")
}

/** Ends the call of `add` that waits for the alert with the id: with the button and the fields, or with exit code 4 or 5. */
function settle(id, answer) {
  const caller = callers.get(id)
  if (!caller) return
  callers.delete(id)
  if (answer.button) return caller.resolve({ button: answer.button, ...answer.fields })
  const timedOut = answer.status === "timeout"
  caller.reject(Object.assign(new Error(timedOut ? `The time of the alert ${id} ran out.` : `The alert ${id} was closed.`), { code: timedOut ? timeoutCode : closedCode }))
}

/** A promise of the answer of the alert with the id, which `settle` keeps. */
function answerOf(id) {
  return new Promise((resolve, reject) => callers.set(id, { resolve, reject }))
}

/** Tells the spots that bind Alerts how an alert ended. */
async function announce(alert, answer, env) {
  await env.emit("answered", { id: alert.id, button: answer.button, status: answer.status, fields: fieldLines(answer.fields) }).catch(() => {})
}

/** Drops what you typed in the fields of an alert. */
async function dropDraft(alert, env) {
  const drafts = await kept(env, draftsKey, {})
  if (!(keyOf(alert) in drafts)) return
  delete drafts[keyOf(alert)]
  await keep(env, draftsKey, drafts)
}

/** Keeps the answer of an alert for `answer` to read, the newest ones only. */
async function keepAnswer(id, answer, env) {
  const answers = await kept(env, answersKey, {})
  delete answers[id]
  answers[id] = answer
  const ids = Object.keys(answers)
  for (const old of ids.slice(0, Math.max(0, ids.length - limit))) delete answers[old]
  await keep(env, answersKey, answers)
}

/** Adds a Timeline entry of an alert that arrived or ended. */
async function remember(alert, words, icon, env) {
  const detail = [alert.from ? `From ${alert.from}` : null, words].filter(Boolean).join(" · ")
  await env.timeline.add({ text: alert.title, title: alert.title, detail, icon, key: alert.id }).catch(() => {})
}

/** Ends an alert: it leaves the card, its answer is kept or sent to the server, its waiting call ends, the spots that
 * bind Alerts hear it, and the Timeline says how it ended. */
async function end(alert, answer, words, env) {
  const alerts = await keptAlerts(env)
  await keep(env, alertsKey, alerts.filter((one) => keyOf(one) !== keyOf(alert)))
  await dropDraft(alert, env)
  if (alert.remote) await post(alert.remote, wire(answer), env)
  else {
    await keepAnswer(alert.id, answer, env)
    settle(alert.id, answer)
  }
  await announce(alert, answer, env)
  await remember(alert, words, "bell", env)
}

/** The alerts that wait, after each one whose time ran out has ended. */
async function waiting(env, now) {
  const alerts = await keptAlerts(env)
  const ended = alerts.filter((alert) => alert.due <= now)
  if (!ended.length) return alerts
  const left = alerts.filter((alert) => alert.due > now)
  await keep(env, alertsKey, left)
  for (const alert of ended) await expired(alert, env)
  return left
}

/** Ends an alert whose time ran out. */
async function expired(alert, env) {
  const answer = { status: "timeout", fields: {} }
  await dropDraft(alert, env)
  if (!alert.remote) {
    await keepAnswer(alert.id, answer, env)
    settle(alert.id, answer)
  }
  await announce(alert, answer, env)
  await remember(alert, "The time ran out", "bell", env)
}

/** The alert that a card's button names. */
async function pressed(input, env) {
  const key = input["openspot.item.data.alert"]
  return (await waiting(env, Date.now())).find((alert) => keyOf(alert) === key)
}

/** The alert with the id, which a program on this Mac sent. */
function byID(alerts, id) {
  return alerts.find((alert) => !alert.remote && alert.id === id)
}

/** Whether the Alerts card is on the panel. */
async function onPanel(env) {
  const listed = openspot.blocks(await env.panel.list().catch(() => ""))
  return listed.find((spot) => spot.item === "alerts")?.panel === "true"
}

/** Shows a notification of an alert that arrived while the card is off the panel, or always when it must. */
async function tell(alert, env, always = false) {
  if (!always && (await onPanel(env))) return
  await env.notify(alert.title, { detail: alert.from ? `From ${alert.from}` : undefined }).catch(() => {})
}

/** How long ago a span of milliseconds began, such as `2m ago`, or `just now`. */
function ago(ms) {
  const minutes = Math.max(0, Math.floor(ms / 60000))
  if (minutes < 1) return "just now"
  if (minutes < 60) return `${minutes}m ago`
  if (minutes < 60 * 24) return `${Math.floor(minutes / 60)}h ago`
  return `${Math.floor(minutes / (60 * 24))}d ago`
}

/** The time of an alert: what is left of an ask, such as `40s left` or `9m left`, or the age of a tell, such as `2m ago`. */
function timeOf(alert, now) {
  if (!alert.waits) return ago(now - (alert.at ?? now))
  if (alert.left < 60) return `${alert.left}s left`
  const minutes = Math.ceil(alert.left / 60)
  return minutes > 60 ? `${Math.ceil(minutes / 60)}h left` : `${minutes}m left`
}

/** A count of minutes in the card's words, such as `9 min`, `2 h` or `3 d`, its hours and days rounded by `round`. */
function minutesWords(minutes, round) {
  if (minutes < 60) return `${minutes} min`
  if (minutes < 60 * 24) return `${round(minutes / 60)} h`
  return `${round(minutes / (60 * 24))} d`
}

/** The time of an alert on the card's head line: what is left of an ask, such as `9 min`, or `<1 min` in its last
 * minute, which stays true until the next reprint, or the age of a tell, such as `2 min ago`. */
function clockOf(alert, now) {
  if (alert.waits) return alert.left < 60 ? "<1 min" : minutesWords(Math.ceil(alert.left / 60), Math.ceil)
  const minutes = Math.max(0, Math.floor((now - (alert.at ?? now)) / 60000))
  return minutes < 1 ? "just now" : `${minutesWords(minutes, Math.floor)} ago`
}

/** Whether an ask is in its last minute, when its time shows in the warning colour. */
function lastMinute(alert) {
  return alert.waits && alert.left < 60
}

/** Who sent an alert and its detail, such as `CI · 14 commits`. */
function senderLine(alert) {
  return [alert.from, alert.detail].filter(Boolean).join(" · ") || undefined
}

/** A count of a word, such as `2 asks`, or none when there is none. */
function counted(count, word) {
  return count ? `${count} ${word}${count === 1 ? "" : "s"}` : null
}

/** The words of the card's button that opens the page of an alert with a form, and of a row that opens its page. */
const answerTitle = "Answer…"

/** The row of an alert: its icon, its title, and who sent it with its detail. */
function alertRow(alert, id, parent, more = {}) {
  return { item: id, parent, title: alert.title, detail: senderLine(alert), icon: alert.icon, "data.alert": alert.item, close: "false", ...more }
}

/** The field blocks of an alert's form, each under its label, with what you typed in it, and their options. */
function fieldBlocks(alert) {
  const id = alert.item
  return openspot.blocks(alert.form).flatMap((block) => {
    if (block.field !== undefined) {
      const { field, parent: _, ...rest } = block
      const value = alert.draft[field] ?? rest.value
      const label = rest.type === "bool" ? [] : [{ text: `${id}.label.${field}`, class: "font-detail text-secondary", value: rest.title || field }]
      return [...label, { field: `${id}.field.${field}`, ...rest, value, action: "draft" }]
    }
    if (block.option !== undefined && block.parent !== undefined) {
      const { option, parent: field, ...rest } = block
      return [{ option: `${id}.option.${field}.${option}`, parent: `${id}.field.${field}`, ...rest, value: rest.value ?? option }]
    }
    return []
  })
}

/** Whether a required field of an alert's form is empty, so its main button waits. */
function lacksField(alert) {
  return alert.form ? openspot.blocks(alert.form).some((block) => block.field !== undefined && block.required === "true" && !alert.draft[block.field]) : false
}

/** What a button of an alert sends, and whether it is on the alert's page. */
function buttonData(alert, button, onPage) {
  return { action: "choose", close: "false", "data.alert": alert.item, "data.button": button.id, "data.page": onPage ? "true" : undefined }
}

/** The button of an alert with a form on the card or its row, which opens its page in place of the buttons that send
 * the fields. */
function answerBlock(alert, parent, id) {
  return { button: `${id}.answer`, parent, class: "grow bg-accent", title: answerTitle, action: `route push ${alert.item}`, shortcut: shortcutOf("main", "card"), close: "false" }
}

/** Whether a button of an alert sends its fields from the card, where they don't show, so the card leaves it out. */
function waitsForPage(alert, button, onPage) {
  return Boolean(alert.form) && !onPage && button.role !== "cancel"
}

/** The button that opens the link of an alert and leaves the alert waiting, if it has one: on the card a round arrow. */
function linkButtons(alert, parent, place) {
  if (!alert.link) return []
  const id = place === "row" ? `${alert.item}.entry` : alert.item
  const look = place === "card" ? { class: "rounded-full sr-only shrink-0", icon: "arrow.up.right" } : { class: "grow" }
  return [{ button: `${id}.link`, parent, ...look, title: "Open", action: openingOf(alert.link) }]
}

/** The buttons that answer an alert, by its place: on the card in a row, the main one last; at the sheet's foot while
 * its row is selected, the same; and on its page the main one first. Off the card, only the main one has a key, `⌘`
 * Return. An alert with a form shows Answer… off its page, which opens it, and an alert that only tells Dismiss, or on
 * the card a round ✕ unless the page is large. */
function answerButtons(alert, parent, place, large = false) {
  const onPage = place === "page"
  const id = place === "row" ? `${alert.item}.entry` : alert.item
  if (!alert.waits) {
    const look = onPage ? {} : place === "row" || large ? { class: "grow" } : { class: "rounded-full sr-only shrink-0", icon: "xmark" }
    return [{ button: `${id}.dismiss`, parent, ...look, title: dismissTitle, shortcut: shortcutOf("dismiss", place), ...buttonData(alert, {}, false) }]
  }
  const blocks = alert.buttons.filter((button) => !waitsForPage(alert, button, onPage)).map((button) => {
    const isMain = button.role === "main"
    const style = [onPage ? null : "grow", isMain ? "bg-accent" : null, isMain && lacksField(alert) ? "opacity-40" : null].filter(Boolean).join(" ") || undefined
    return { button: `${id}.${button.id}`, parent, class: style, title: button.title, shortcut: shortcutOf(button.role, place), ...buttonData(alert, button, onPage) }
  })
  if (onPage) return [blocks.at(-1), ...blocks.slice(0, -1)]
  return alert.form ? [...blocks, answerBlock(alert, parent, id)] : blocks
}

/** The kinds of block that the view of an alert takes, since `openspot.blocks` keeps no order of keys. */
const viewKinds = ["button", "picture", "number", "text", "box"]

/** The sender's own view of an alert, its ids made its own, with each of its buttons answering by its key. */
function ownView(alert, parent, onPage) {
  const id = alert.item
  const buttons = Object.fromEntries(alert.buttons.map((button) => [button.id, button]))
  const blocks = openspot.blocks(alert.view).flatMap((block) => {
    const kind = viewKinds.find((word) => block[word] !== undefined)
    const { [kind]: name, parent: inner, ...rest } = block
    const own = { [kind]: `${id}.${name}`, parent: inner ? `${id}.${inner}` : parent, ...rest }
    if (kind !== "button") return [own]
    const button = buttons[name]
    if (waitsForPage(alert, button, onPage)) return []
    return [{ ...own, shortcut: shortcutOf(button.role, onPage ? "page" : "card"), ...buttonData(alert, button, onPage) }]
  })
  return alert.form && !onPage ? [...blocks, answerBlock(alert, parent, id)] : blocks
}

/** The rows of the card: two for an ask, one for a tell, and more for a larger view, up to four. */
function rowsOf(alert) {
  if (alert.view) return Math.min(4, 1 + Math.ceil(openspot.blocks(alert.view).length / 3))
  return alert.waits ? 2 : 1
}

/** The longest question that leaves room for the detail under it, in characters: one line of `titleClass` on a
 * card four columns wide. */
const oneLine = 28

/** The classes of an alert's question or title on the card. */
const titleClass = "font-subheading font-semibold text-fit"

/** The head line of an alert on the card: its icon when it sends one and who sent it, or its title when it names
 * neither, then its time, in a pill for an ask, which takes the warning colour in its last minute. */
function headLine(alert, parent, title) {
  const id = `${alert.item}.head`
  const who = `${id}.who`
  const named = Boolean(alert.icon || alert.from || !title)
  const time = alert.waits
    ? { class: "font-detail tabular-nums px-2 py-0.5 rounded-full bg-current/15 shrink-0", color: lastMinute(alert) ? "warn" : undefined }
    : { class: "font-detail text-secondary shrink-0" }
  return [
    { box: id, parent, class: `flex-row ${named ? "items-center" : "items-start"} justify-between gap-2` },
    named ? { box: who, parent: id, class: "grow flex-row items-center gap-1.5" } : { ...title, parent: id, class: `${title.class} grow` },
    alert.icon ? { picture: `${id}.icon`, parent: who, class: "size-4", value: alert.icon } : null,
    alert.from ? { text: `${id}.from`, parent: who, class: "font-detail text-secondary truncate", value: alert.from } : null,
    { text: `${id}.time`, parent: id, ...time, value: alert.clock },
    named ? title : null,
  ].filter(Boolean)
}

/** The page of an alert on the card. A tell alone is its head line and its title with its ✕ beside them. Any other
 * page is its head line, then its question, with its detail under a question of one line and the arrow of its link beside them, or the sender's own view,
 * then its buttons. */
function cardPage(alert, rows) {
  const id = alert.item
  if (!alert.waits && rows === 1) {
    const line = `${id}.line`
    const words = `${id}.words`
    return [
      { box: id, parent: "alerts", class: "grow justify-center" },
      { box: line, parent: id, class: "flex-row items-center gap-inner" },
      { box: words, parent: line, class: "grow gap-0.5" },
      ...headLine(alert, words, { text: `${id}.title`, parent: words, class: `${titleClass} truncate`, value: alert.title }),
      ...linkButtons(alert, line, "card"),
      ...answerButtons(alert, line, "card"),
    ]
  }
  const top = `${id}.top`
  const buttons = `${id}.buttons`
  const lead = alert.link ? `${id}.lead` : top
  const words = alert.link ? `${id}.words` : top
  const title = alert.view ? null : { text: `${id}.title`, parent: words, class: `${titleClass} line-clamp-2`, value: alert.title }
  return [
    { box: id, parent: "alerts", class: "grow gap-inner justify-between" },
    { box: top, parent: id, class: "gap-1" },
    ...headLine(alert, top, alert.link ? null : title),
    ...(alert.link ? [{ box: lead, parent: top, class: "flex-row items-center gap-inner" }, { box: words, parent: lead, class: "grow gap-1" }, title] : []),
    ...(alert.view ? ownView(alert, id, false) : [
      alert.detail && alert.title.length <= oneLine ? { text: `${id}.detail`, parent: words, class: "font-detail text-secondary truncate", value: alert.detail } : null,
      ...linkButtons(alert, lead, "card"),
      { box: buttons, parent: id, class: "flex-row gap-inner" },
      ...answerButtons(alert, buttons, "card", true),
    ]),
  ].filter(Boolean)
}

/** The list of the sheet. */
function listBox(more = {}) {
  return { box: "list", role: "list", recents: "false", ...more }
}

/** The box at the foot of a sheet that holds its buttons. */
function footBox(id) {
  return { box: id, class: "gap-inner pt-2" }
}

/** A section of the sheet's list: its head, then a group of rows. */
function section(id, title) {
  return [{ text: `${id}-head`, parent: "list", class: "font-section", value: title }, { box: id, parent: "list" }]
}

/** The time of an alert at the end of its row in the sheet, in the warning colour in its last minute. */
function timeBlock(alert, row) {
  return { number: `${row}.time`, parent: row, display: alert.time, color: lastMinute(alert) ? "warn" : undefined }
}

/** The row of an alert in the sheet, with its time at the end: Return opens its page, and its buttons show at the
 * sheet's foot while it is selected. */
function listRow(alert, group) {
  const id = `${alert.item}.entry`
  return [
    alertRow(alert, id, group, { action: `route push ${alert.item}` }),
    timeBlock(alert, id),
    alert.waits ? { button: "press", parent: id, title: answerTitle } : null,
    ...linkButtons(alert, id, "row"),
    ...answerButtons(alert, id, "row"),
  ].filter(Boolean)
}

/** The frame of the alerts: on the card a page for each in a stack, as tall as the tallest page, and on the sheet a
 * list of the asks, then the tells. */
function alertsFrame(alerts) {
  const asks = alerts.filter((alert) => alert.waits)
  const tells = alerts.filter((alert) => !alert.waits)
  const groups = [["asks", "Ask you", asks], ["tells", "Tell you", tells]].filter(([, , some]) => some.length)
  const rows = Math.max(...alerts.map(rowsOf))
  return [
    { frame: "", rows: String(rows), detail: [counted(asks.length, "ask"), counted(tells.length, "tell")].filter(Boolean).join(" · "), class: "gap-inner" },
    { box: "alerts", role: "stack", class: "grow gap-section sheet:hidden" },
    ...alerts.flatMap((alert) => cardPage(alert, rows)),
    listBox({ class: "card:hidden" }),
    ...groups.flatMap(([id, title, some]) => [...section(id, title), ...some.flatMap((alert) => listRow(alert, id))]),
  ]
}

/** The page of one alert: who sent it and its time left, its question and detail, its fields, then its buttons. */
function alertPage(alert) {
  const id = alert.item
  return [
    { frame: "", title: alert.from, detail: alert.time, icon: alert.icon, class: "gap-inner" },
    ...(alert.view ? ownView(alert, undefined, true) : [
      { text: `${id}.title`, class: "font-title", value: alert.title },
      alert.detail ? { text: `${id}.detail`, class: "font-detail text-secondary", value: alert.detail } : null,
    ]),
    ...(alert.form ? fieldBlocks(alert) : []),
    ...(alert.view ? [] : [footBox(`${id}.foot`), ...answerButtons(alert, `${id}.foot`, "page"), ...linkButtons(alert, `${id}.foot`, "page")]),
  ].filter(Boolean)
}

/** The command that sends an alert from this Mac. */
const macCommand = 'openspot spot run alerts add title="Done"'

/** The action that opens the senders in Settings. */
const openSenders = "app settings --at spot/alerts"

/** The sheet with no alert: an example alert, which no press reaches, the two ways to send one, Return on each of
 * which copies the command or opens the senders, and a button that opens the senders. */
function emptyFrame() {
  const example = { item: "example", title: "Deploy build 412?", from: "CI", detail: "an example", icon: "📦", waits: true, left: 540, time: "9m left" }
  return [
    { frame: "", detail: "Nothing waiting", class: "gap-inner" },
    listBox(),
    alertRow(example, "example", "list", { selectable: "false" }),
    timeBlock(example, "example"),
    ...section("send", "Send one"),
    { item: "mac", parent: "send", title: "From this Mac", detail: macCommand, icon: "terminal", action: "copy", "data.command": macCommand, close: "false" },
    { button: "press", parent: "mac", title: "Copy Command" },
    { item: "anywhere", parent: "send", title: "From anywhere", detail: "Add a sender, then run its curl", icon: "cloud", action: openSenders, close: "false" },
    footBox("foot"),
    { button: "settings", parent: "foot", class: "bg-accent", title: "Add a Sender…", shortcut: "cmd+return", action: openSenders, close: "false" },
  ]
}

/** Whether the spot's own sheet shows, so an empty list draws the page that says how to start. */
async function sheetShows(input, env) {
  if (input["openspot.event"] === "openspot.sheet.open") return true
  return openspot.blocks(await env.panel.state())[0]?.sheet === "alerts"
}

/** The frame of the card and the sheet, after a read of the server at each open of the panel and each minute it's open. The
 * page of one alert, whose route is its card id, shows only that alert. */
async function frame(input, env, reads) {
  if (reads || openings.includes(input["openspot.event"])) await read(env)
  const now = Date.now()
  const drafts = await kept(env, draftsKey, {})
  const route = input["openspot.route"] || ""
  const alerts = (await waiting(env, now)).map((alert) => ({ ...shown(alert, now), draft: drafts[keyOf(alert)] || {} }))
  const routed = route ? alerts.find((alert) => alert.item === route) : undefined
  if (routed) return alertPage(routed)
  if (!alerts.length || route) return route || (await sheetShows(input, env)) ? emptyFrame() : [{ frame: "" }]
  return alertsFrame(alerts)
}

/** The fields of an alert's form that a press or a change sent, each by its name. */
function sentFields(alert, input) {
  const prefix = `${keyOf(alert)}.field.`
  return Object.fromEntries(Object.entries(input).filter(([key]) => key.startsWith(prefix)).map(([key, value]) => [key.slice(prefix.length), [].concat(value).join("\n")]))
}

/** The fields of an alert's form that a press sent, over what you typed before, with no empty one. */
function typed(alert, input, drafts) {
  return Object.fromEntries(Object.entries({ ...(drafts[keyOf(alert)] || {}), ...sentFields(alert, input) }).filter(([, value]) => value !== ""))
}

// Senders

/** The words of the alert that a new sender's command sends. */
const exampleTitle = "Hello from curl"

/** How long ago a sender last sent, such as `Sent 2h ago`, or `Never sent`. */
function lastSent(used, now) {
  return used ? `Sent ${ago(now - Date.parse(used))}` : "Never sent"
}

/** The senders of your account as the rows of the Senders setting, each with when it last sent and its notify switch,
 * or none when the server can't be read. */
async function senderRows(env) {
  let listed = []
  try {
    listed = openspot.blocks(await (await call("/senders", env)).text()).filter((block) => block.item)
    await keepSenders(listed.length > 0, env)
  } catch {}
  const now = Date.now()
  return [
    { frame: "" },
    { box: "list", role: "list", new: "sender-add" },
    { button: "sender-remove", title: "Remove", shortcut: "cmd+backspace", scope: "item", confirm: "Removing the sender." },
    ...listed.flatMap((sender) => [
      { item: sender.item, parent: "list", title: sender.item, detail: lastSent(sender.used, now), "data.name": sender.item },
      { field: "sender-notify", parent: sender.item, type: "bool", title: "Notify", value: sender.notify === "false" ? "false" : "true" },
    ]),
  ]
}

/** The form that asks for the name of a new sender. */
function nameForm() {
  return [
    { form: "sender-add", title: "Add a Sender", wait: "Adding the sender" },
    { field: "name", title: "Name", placeholder: "Such as CI or Home server", required: "true" },
    { button: "sender-add", title: "Add" },
  ]
}

/** The form that shows a new sender's command once, with its token in it, and copies it. */
function tokenForm(name, url) {
  return [
    { form: "copy", title: `${name} can send alerts` },
    { field: "command", title: "Copy it now: it shows only once.", value: `curl -d 'title=${exampleTitle}' ${url}`, readonly: "true" },
    { button: "copy", title: "Copy Command", shortcut: "cmd+return" },
  ]
}

// Server

/** The cache key of whether your account has a sender, so that Alerts reads the server. */
const sendersKey = "senders"

/** The cache key of each answer to an alert of the server that the server has not taken yet, by its key. */
const unsentKey = "unsent"

/** The cache key of the timer of the next slow read, as its id and its time. */
const readTimerKey = "read-timer"

/** The seconds between two reads of the server while the panel is closed and an alert of the server asks. */
const slowRead = 900

/** The address of Openspot's api, which keeps your senders and the alerts they send. */
const api = "https://api.openspot.sh/alerts"

/** The answer of an alert as the server takes it: the button and each field, or the status. */
function wire(answer) {
  return answer.button ? { button: answer.button, ...answer.fields } : { status: answer.status }
}

/** A call to the api, signed as your account, that gives back its answer or throws with the server's reason. */
async function call(path, env, method = "GET", body) {
  const answer = await env.fetch(api + path, { method, body, headers: body ? { "Content-Type": "text/plain; charset=utf-8" } : {}, authorize: true })
  if (answer.ok || answer.status === 404 || answer.status === 409) return answer
  const why = await answer.json().then((refusal) => refusal.error, () => "")
  throw new Error(why || `The server answered ${answer.status}.`)
}

/** Lines of `key=value`, each new line in a value written as `\n`. */
function lines(values) {
  return Object.entries(values).map(([key, value]) => `${key}=${String(value).replace(/\n/g, "\\n")}\n`).join("")
}

/** A part of a path, such as the name of a sender. */
function part(name) {
  return encodeURIComponent(name)
}

/** Sends the answer to an alert of the server, or keeps it to send again when the server can't be reached. */
async function post(key, answer, env) {
  const unsent = await kept(env, unsentKey, {})
  try {
    await call(`/${part(key)}/answer`, env, "POST", lines(answer))
    if (!unsent[key]) return
    delete unsent[key]
  } catch {
    unsent[key] = answer
  }
  await keep(env, unsentKey, unsent)
}

/** An alert of the server, from an item that `GET /alerts` gives. */
function remoteAlert(block) {
  const alert = Object.fromEntries(["id", "title", "detail", "icon", "from", "approve", "reject", "form", "view"].map((key) => [key, block[key] || undefined]))
  return { ...alert, remote: block.item, notify: block.notify === "true", due: Date.parse(block.due) }
}

/** Reads the alerts of the server once your account has a sender: sends each answer it hasn't taken yet, then puts
 * each of its alerts on the card in place of the ones it no longer has, and keeps the timer of the next slow read. */
async function read(env) {
  if ((await env.cache.get(sendersKey).catch(() => null))?.value !== "true") return
  let listed
  try {
    listed = openspot.blocks(await (await call("", env)).text()).filter((block) => block.item && block.title && block.due).map(remoteAlert)
  } catch {
    return keepReading(env)
  }
  const keys = new Set(listed.map((alert) => alert.remote))
  const unsent = await kept(env, unsentKey, {})
  const answered = new Set(Object.keys(unsent))
  for (const key of answered) if (keys.has(key)) await post(key, unsent[key], env)
  const now = Date.now()
  const alerts = await keptAlerts(env)
  const fresh = listed.filter((alert) => alert.due > now && !answered.has(alert.remote)).map((alert) => ({ ...alert, at: alerts.find((one) => one.remote === alert.remote)?.at ?? now }))
  const gone = alerts.filter((alert) => alert.remote && !fresh.some((one) => one.remote === alert.remote))
  const arrived = fresh.filter((alert) => !alerts.some((one) => one.remote === alert.remote))
  let next = alerts.filter((alert) => !gone.includes(alert)).map((alert) => (alert.remote ? fresh.find((one) => one.remote === alert.remote) : alert))
  for (const alert of arrived) next = placed(next, alert)
  if (JSON.stringify(next) !== JSON.stringify(alerts)) await keep(env, alertsKey, next)
  await keepReading(env)
  const left = await kept(env, unsentKey, {})
  const listedUnsent = Object.fromEntries(Object.entries(left).filter(([key]) => keys.has(key)))
  if (Object.keys(listedUnsent).length !== Object.keys(left).length) await keep(env, unsentKey, listedUnsent)
  for (const alert of gone) {
    await dropDraft(alert, env)
    await remember(alert, "Closed", "bell", env)
  }
  for (const alert of arrived) await remember(alert, buttonsOf(alert).length ? "Waiting" : null, "bell.badge", env)
  const notified = arrived.filter((alert) => alert.notify)
  if (notified.length && !(await panelOpen(env))) return tell(notified[0], env, true)
  if (arrived.length) await tell(arrived[0], env)
}

/** Keeps one timer that reads the server in `slowRead` seconds while an alert of the server asks, and none otherwise. */
async function keepReading(env) {
  const asks = (await keptAlerts(env)).some((alert) => alert.remote && buttonsOf(alert).length > 0)
  const timer = await kept(env, readTimerKey, null)
  if (asks && timer?.at > Date.now()) return
  if (timer) await env.timer.remove(timer.id).catch(() => "")
  if (!asks) return timer ? keep(env, readTimerKey, null) : undefined
  const at = Math.ceil(Date.now() / 1000 + slowRead) * 1000
  const id = String(await env.timer.add(new Date(at).toISOString().replace(".000Z", "Z"), "read")).trim()
  await keep(env, readTimerKey, { id, at })
}

/** Whether the panel is open. */
async function panelOpen(env) {
  return openspot.blocks(await env.panel.state().catch(() => ""))[0]?.open === "true"
}

/** Keeps whether your account has a sender, so that Alerts reads the server only then. */
async function keepSenders(has, env) {
  const value = has ? "true" : ""
  if ((await env.cache.get(sendersKey).catch(() => null))?.value !== value) await env.cache.set(sendersKey, value)
}

/** The events of an open of the panel, at which Alerts reads the server. */
const openings = ["openspot.panel.open", "openspot.spot.want"]

export default {
  async show(input, env) {
    return frame(input, env)
  },
  async every(input, env) {
    return frame(input, env, await panelOpen(env))
  },
  async read(input, env) {
    await read(env)
  },
  async add(input, env) {
    const { alert, lasts } = given(input)
    const now = Date.now()
    const alerts = await waiting(env, now)
    const id = input.id || newID()
    const old = byID(alerts, id)
    const waits = buttonsOf(alert).length > 0
    const due = lasts ? now + lasts * 1000 : old && buttonsOf(old).length > 0 === waits ? old.due : now + (waits ? askTime : tellTime) * 1000
    const fresh = { ...alert, id, due, at: now }
    const others = alerts.filter((one) => one !== old)
    let room = others
    if (!old && room.length >= limit) {
      const oldest = waits ? room.find((one) => !buttonsOf(one).length) : undefined
      if (!oldest) throw new Error(`${limit} alerts already wait. Try again when one has left.`)
      room = room.filter((one) => one !== oldest)
    }
    const asks = waits && !callers.has(id)
    const answer = asks ? answerOf(id) : null
    if (old && buttonsOf(old).length > 0 === waits) {
      await keep(env, alertsKey, alerts.map((one) => (one === old ? fresh : one)))
    } else if (old) {
      await keep(env, alertsKey, placed(others, fresh))
    } else {
      await keep(env, alertsKey, placed(room, fresh))
      const answers = await kept(env, answersKey, {})
      if (answers[id]) {
        delete answers[id]
        await keep(env, answersKey, answers)
      }
      await remember(fresh, waits ? "Waiting" : null, "bell.badge", env)
      await tell(fresh, env)
    }
    if (!asks) return { id }
    if (due !== old?.due) await env.timer.add(new Date(Math.ceil(due / 1000) * 1000).toISOString().replace(".000Z", "Z"), "expire", { id, due: String(due) })
    return answer
  },
  async answer(input, env) {
    const id = input.id
    if (byID(await waiting(env, Date.now()), id)) throw new Error(`The alert ${id} still waits for an answer.`)
    const answer = (await kept(env, answersKey, {}))[id] || { status: "closed", fields: {} }
    return { ...answer.fields, button: answer.button, status: answer.status, fields: fieldLines(answer.fields) }
  },
  async remove(input, env) {
    const alert = byID(await waiting(env, Date.now()), input.id)
    if (!alert) throw new Error(`No alert waits with the id ${input.id}.`)
    await end(alert, { status: "closed", fields: {} }, "Closed", env)
  },
  async expire(input, env) {
    const alerts = await keptAlerts(env)
    const alert = byID(alerts, input.id)
    if (!alert || String(alert.due) !== input.due) return
    await keep(env, alertsKey, alerts.filter((one) => one !== alert))
    await expired(alert, env)
  },
  async list(input, env) {
    return { id: (await waiting(env, Date.now())).filter((alert) => !alert.remote).map((alert) => alert.id) }
  },
  async choose(input, env) {
    const alert = await pressed(input, env)
    if (!alert) return
    const buttons = buttonsOf(alert)
    if (!buttons.length) return end(alert, { status: "closed", fields: {} }, "Dismissed", env)
    const button = buttons.find((one) => one.id === input["openspot.item.data.button"])
    if (!button) return
    const fields = typed(alert, input, await kept(env, draftsKey, {}))
    if (button.role === "main" && lacksField({ ...alert, draft: fields })) return
    await end(alert, { button: button.id, status: "answered", fields }, `You chose ${button.title}`, env)
    if (input["openspot.item.data.page"] === "true") await env.route.close().catch(() => {})
  },
  async draft(input, env) {
    const drafts = await kept(env, draftsKey, {})
    let changed = false
    for (const alert of await keptAlerts(env)) {
      const sent = sentFields(alert, input)
      if (!Object.keys(sent).length) continue
      const draft = { ...(drafts[keyOf(alert)] || {}), ...sent }
      if (JSON.stringify(draft) === JSON.stringify(drafts[keyOf(alert)] || {})) continue
      drafts[keyOf(alert)] = draft
      changed = true
    }
    if (changed) await keep(env, draftsKey, drafts)
  },
  async senders(input, env) {
    return senderRows(env)
  },
  async delivery() {
    return [
      { frame: "" },
      { box: "list", role: "list" },
      { item: "mac", parent: "list", title: "This Mac", detail: "When you open the panel", icon: "laptopcomputer" },
    ]
  },
  async "sender-add"(input, env) {
    const name = (input.name || "").trim()
    if (!name) return nameForm()
    const answer = await call("/senders", env, "POST", lines({ name }))
    const token = openspot.blocks(await answer.text())[0]?.token
    if (!token) throw new Error(`The server gave no token for ${name}.`)
    await keepSenders(true, env)
    return tokenForm(name, `${answer.url.replace(/\/senders$/, "")}/${token}`)
  },
  async copy(input, env) {
    await env.clipboard.copy(undefined, { stdin: input.command ?? input["openspot.item.data.command"] })
  },
  async "sender-remove"(input, env) {
    await call(`/senders/${part(input["openspot.item"])}`, env, "DELETE")
  },
  async "sender-notify"(input, env) {
    await call(`/senders/${part(input["openspot.item.data.name"])}`, env, "PATCH", lines({ notify: input["openspot.value"] === "true" }))
  },
}
