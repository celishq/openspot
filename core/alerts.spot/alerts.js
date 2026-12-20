/** The alerts that programs send with `openspot spot run alerts send`, and that spots that bind Alerts send with
 * `alerts.send`. Alerts keeps each alert in its cache until it ends, and keeps each answer for `answer` to read. The card
 * shows a page for each alert, an ask before a tell, and takes no room when none waits. A page is the default view of the
 * alert's words and buttons, or the sender's own view, never a mix. Return presses the main button and ⌫ the other
 * one, or Dismiss on an alert that only tells, and the hint says the time left and who it is from. A button of an
 * alert with a form opens the form, and Save answers with its fields. The sheet lists the same alerts, or, with none,
 * says what to try. An alert that arrives while the card is off the panel shows a notification, whose click opens
 * the sheet, and the Timeline keeps each alert and how it ended. Its Settings list the senders of your account, which
 * send alerts from anywhere: + names one and shows its command once, − or ⌘⌫ revokes one, and each has a Notify switch. */

/** The cache key of the alerts that wait, in the order the card shows them. */
const alertsKey = "alerts"

/** The cache key of the answer of each alert that ended, by its id. */
const answersKey = "answers"

/** The cache key of the alert and the button whose form is open. */
const askingKey = "asking"

/** The cache key of whether your account has a sender, so that Alerts reads the server. */
const sendersKey = "senders"

/** The cache key of each answer to an alert of the server that the server has not taken yet, by its key. */
const unsentKey = "unsent"

/** The address of Openspot's api, which keeps your senders and the alerts they send. */
const api = "https://api.openspot.sh/alerts"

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

/** The words of the alert that a new sender's command sends. */
const exampleTitle = "Hello from curl"

/** The seconds of each unit of a timeout. */
const units = { s: 1, m: 60, h: 3600, d: 86400 }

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

/** The seconds of a timeout, such as `90s`, `10m` or `2h`, up to a day. */
function secondsOf(text) {
  const match = /^([1-9][0-9]*)([smhd])$/.exec(text)
  const seconds = match ? Number(match[1]) * units[match[2]] : NaN
  if (!(seconds <= longest)) throw new Error(`timeout takes a time of up to 24 hours, such as 90s, 10m or 2h: ${text}`)
  return seconds
}

/** The buttons of an alert in order, each with its key: Return on the last, ⌫ on the first unless it asks a question. */
function buttonsOf(alert) {
  const pressed = alert.view
    ? openspot.blocks(alert.view).filter((block) => block.button !== undefined).map((block) => ({ id: block.button, title: block.title || block.button }))
    : [["reject", alert.reject], ["approve", alert.approve]].filter(([, title]) => title).map(([id, title]) => ({ id, title }))
  const question = isQuestion(alert)
  return pressed.map((button, place) => ({
    ...button,
    shortcut: place === pressed.length - 1 ? "return" : place === 0 && !question ? "backspace" : undefined,
  }))
}

/** Whether the form of an alert asks a question: a field with a choice, or one that is required. */
function isQuestion(alert) {
  return alert.form ? openspot.blocks(alert.form).some((block) => block.field !== undefined && (String(block.type || "").includes("choice") || block.required === "true")) : false
}

/** The card's id of an alert. */
function keyOf(alert) {
  return alert.remote ? `remote.${alert.remote}` : `local.${alert.id}`
}

/** An alert as the card and the sheet show it: its buttons, whether it waits, and its seconds left. */
function shown(alert, now) {
  const buttons = buttonsOf(alert)
  return { ...alert, item: keyOf(alert), buttons, waits: buttons.length > 0, left: Math.max(0, Math.ceil((alert.due - now) / 1000)) }
}

/** The alert that `send` was given, or why it can't show. */
function given(input) {
  const alert = Object.fromEntries(["title", "detail", "icon", "from", "approve", "reject", "form", "view"].map((key) => [key, input[key] || undefined]))
  if (input.id !== undefined && !/^[A-Za-z0-9._-]{1,64}$/.test(input.id)) throw new Error(`An id takes 1 to 64 letters, digits, ., - or _: ${input.id}`)
  if (alert.view && (alert.approve || alert.reject)) throw new Error("A view holds its own buttons, such as a button=approve block, so leave out approve and reject.")
  if (alert.reject && !alert.approve) throw new Error("An alert with reject needs approve too.")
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

/** Ends an alert: it leaves the card, its answer is kept or sent to the server, and the Timeline says how it ended. */
async function end(alert, answer, words, env) {
  const alerts = await kept(env, alertsKey, [])
  await keep(env, alertsKey, alerts.filter((one) => keyOf(one) !== keyOf(alert)))
  if (alert.remote) await post(alert.remote, answer, env)
  else await keepAnswer(alert.id, answer, env)
  await remember(alert, words, "bell", env)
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
 * each of its alerts on the card in place of the ones it no longer has. */
async function read(env) {
  if ((await env.cache.get(sendersKey).catch(() => null))?.value !== "true") return
  let listed
  try {
    listed = openspot.blocks(await (await call("", env)).text()).filter((block) => block.item && block.title && block.due).map(remoteAlert)
  } catch {
    return
  }
  const keys = new Set(listed.map((alert) => alert.remote))
  const unsent = await kept(env, unsentKey, {})
  const answered = new Set(Object.keys(unsent))
  for (const key of answered) if (keys.has(key)) await post(key, unsent[key], env)
  const now = Date.now()
  const alerts = await kept(env, alertsKey, [])
  const fresh = listed.filter((alert) => alert.due > now && !answered.has(alert.remote))
  const gone = alerts.filter((alert) => alert.remote && !fresh.some((one) => one.remote === alert.remote))
  const arrived = fresh.filter((alert) => !alerts.some((one) => one.remote === alert.remote))
  let next = alerts.filter((alert) => !gone.includes(alert)).map((alert) => (alert.remote ? fresh.find((one) => one.remote === alert.remote) : alert))
  for (const alert of arrived) next = placed(next, alert)
  if (JSON.stringify(next) !== JSON.stringify(alerts)) await keep(env, alertsKey, next)
  const left = await kept(env, unsentKey, {})
  const listedUnsent = Object.fromEntries(Object.entries(left).filter(([key]) => keys.has(key)))
  if (Object.keys(listedUnsent).length !== Object.keys(left).length) await keep(env, unsentKey, listedUnsent)
  for (const alert of gone) await remember(alert, "Closed", "bell", env)
  for (const alert of arrived) await remember(alert, buttonsOf(alert).length ? "Waiting" : null, "bell.badge", env)
  const notified = arrived.filter((alert) => alert.notify)
  if (notified.length && !(await panelOpen(env))) return tell(notified[0], env, true)
  if (arrived.length) await tell(arrived[0], env)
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

/** The alerts that wait, after each one whose time ran out has ended. */
async function waiting(env, now) {
  const alerts = await kept(env, alertsKey, [])
  const ended = alerts.filter((alert) => alert.due <= now)
  if (!ended.length) return alerts
  const left = alerts.filter((alert) => alert.due > now)
  await keep(env, alertsKey, left)
  for (const alert of ended) {
    await keepAnswer(alert.id, { status: "timeout" }, env)
    await remember(alert, "The time ran out", "bell", env)
  }
  return left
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

/** The time left of an alert, from its seconds, such as `9m left` or `2h left`. */
function timeLeft(seconds) {
  const minutes = Math.max(1, Math.ceil(Number(seconds) / 60))
  return minutes > 60 ? `${Math.ceil(minutes / 60)}h left` : `${minutes}m left`
}

/** The words of an alert in the hint: its time left while it waits, and who it is from. */
function hintWords(alert) {
  return [alert.waits ? timeLeft(alert.left) : null, alert.from ? `from ${alert.from}` : null].filter(Boolean).join(" · ")
}

/** The buttons of a page in the default view: the alert's buttons, or Dismiss on an alert that only tells. */
function buttonBlocks(alert, parent) {
  if (!alert.buttons.length) {
    return [{ button: `${alert.item}.dismiss`, parent, class: "grow", title: dismissTitle, action: "dismiss", shortcut: "backspace", close: "false", "data.alert": alert.item }]
  }
  return alert.buttons.map((button, place) => ({
    button: `${alert.item}.${button.id}`,
    parent,
    class: place === alert.buttons.length - 1 ? "grow bg-accent" : "grow",
    title: button.title,
    action: "choose",
    shortcut: button.shortcut,
    close: "false",
    "data.alert": alert.item,
    "data.button": button.id,
  }))
}

/** The default view of an alert: its icon, who it is from, its title and detail, then its buttons. */
function defaultPage(alert) {
  const id = alert.item
  return [
    { box: `${id}.words`, parent: id, class: "flex-row items-center gap-3" },
    alert.icon ? { picture: `${id}.icon`, parent: `${id}.words`, class: "size-5 shrink-0", value: alert.icon } : null,
    { box: `${id}.text`, parent: `${id}.words`, class: "grow gap-1" },
    alert.from ? { text: `${id}.from`, parent: `${id}.text`, class: "font-detail text-secondary truncate", value: alert.from } : null,
    { text: `${id}.title`, parent: `${id}.text`, class: "font-title truncate", value: alert.title },
    alert.detail ? { text: `${id}.detail`, parent: `${id}.text`, class: "font-detail text-secondary line-clamp-2", value: alert.detail } : null,
    { box: `${id}.buttons`, parent: id, class: "flex-row gap-inner" },
    ...buttonBlocks(alert, `${id}.buttons`),
  ].filter(Boolean)
}

/** The kinds of block that the view of an alert takes, since `openspot.blocks` keeps no order of keys. */
const viewKinds = ["button", "picture", "number", "text", "box"]

/** The sender's own view of an alert, its ids made its own, with each of its buttons answering by its key. */
function ownPage(alert) {
  const id = alert.item
  const keys = Object.fromEntries(alert.buttons.map((button) => [button.id, button.shortcut]))
  return openspot.blocks(alert.view).map((block) => {
    const kind = viewKinds.find((word) => block[word] !== undefined)
    const name = block[kind]
    const { [kind]: _, parent, ...rest } = block
    const own = { [kind]: `${id}.${name}`, parent: parent ? `${id}.${parent}` : id, ...rest }
    if (kind !== "button") return own
    return { ...own, action: "choose", shortcut: keys[name], close: "false", "data.alert": id, "data.button": name }
  })
}

/** The rows a page takes on the card: more for a detail, buttons or a larger view, up to four. */
function rowsOf(alert) {
  if (alert.view) return Math.min(4, 1 + Math.ceil(openspot.blocks(alert.view).length / 3))
  const long = alert.detail && (alert.detail.length > 80 || alert.detail.includes("\n"))
  return Math.min(4, 1 + (alert.buttons.length || alert.detail ? 1 : 0) + (long ? 1 : 0))
}

/** The frame of the alerts: a page for each in a stack, as tall as the tallest page, or no block when none waits. */
function stackFrame(alerts) {
  if (!alerts.length) return [{ frame: "" }]
  const pages = alerts.flatMap((alert) => {
    const words = hintWords(alert)
    return [
      { box: alert.item, parent: "alerts", class: "gap-inner" },
      ...(alert.view ? ownPage(alert) : defaultPage(alert)),
      words ? { text: `${alert.item}.hint`, parent: alert.item, class: "hidden hint:flex", value: words } : null,
    ].filter(Boolean)
  })
  return [
    { frame: "", rows: String(Math.max(...alerts.map(rowsOf))), class: "gap-inner" },
    { box: "alerts", role: "stack", class: "gap-section card:flex" },
    ...pages,
  ]
}

/** The sheet with no alert: three things to try, and a button that opens the senders. */
function emptyPage() {
  const facts = [
    ["terminal", "terminal", "Run `openspot spot run alerts send title=Done`"],
    ["ask", "questionmark.bubble", "Add `approve=Yes` to ask and wait"],
    ["anywhere", "cloud", "Add a sender to send from anywhere"],
  ]
  return [
    { frame: "", detail: "", class: "gap-0" },
    { text: "title", class: "font-heading px-1.5 pt-2", value: "Nothing waiting" },
    { box: "facts", class: "gap-3 px-1.5 pt-4", children: facts.map(([id, icon, words]) => (
      { box: id, class: "flex-row items-center gap-3", children: [
        { picture: `${id}-icon`, class: "size-4 shrink-0 text-accent", value: icon },
        { text: `${id}-words`, class: "grow", value: words },
      ] })) },
    { box: "foot", class: "gap-2 px-1.5 pt-6", children: [
      { button: "settings", title: "Add a Sender…", action: "app settings --at spot/alerts", close: "false" },
    ] },
  ]
}

/** Whether the spot's own sheet shows, so an empty list draws the page that says how to start. */
async function sheetShows(input, env) {
  if (input["openspot.event"] === "openspot.sheet.open") return true
  return openspot.blocks(await env.panel.state())[0]?.sheet === "alerts"
}

/** The form of an alert, which Save sends with the pressed button. */
async function formOf(alert, button, env) {
  await env.cache.set(askingKey, JSON.stringify({ alert: alert.item, button: button.id, title: button.title }))
  return `form=save\ntitle=${alert.title.replace(/\n/g, " ")}\n${alert.detail ? `detail=${alert.detail.replace(/\n/g, " ")}\n` : ""}\n${alert.form}`
}

/** The events of an open of the panel, at which Alerts reads the server. */
const openings = ["openspot.panel.open", "openspot.spot.want"]

/** The frame of the card or the sheet, after a read of the server at each open of the panel and each minute. */
async function frame(input, env, reads) {
  if (reads || openings.includes(input["openspot.event"])) await read(env)
  const now = Date.now()
  const alerts = (await waiting(env, now)).map((alert) => shown(alert, now))
  if (!alerts.length && (await sheetShows(input, env))) return emptyPage()
  return stackFrame(alerts)
}

/** How long ago a sender last sent, such as `Sent 2h ago`, or `Never sent`. */
function lastSent(used, now) {
  if (!used) return "Never sent"
  const minutes = Math.max(0, Math.floor((now.getTime() - new Date(used).getTime()) / 60000))
  if (minutes < 1) return "Sent just now"
  if (minutes < 60) return `Sent ${minutes}m ago`
  if (minutes < 60 * 24) return `Sent ${Math.floor(minutes / 60)}h ago`
  return `Sent ${Math.floor(minutes / (60 * 24))}d ago`
}

/** The senders of your account as the rows of the Senders setting, each with when it last sent and its notify switch,
 * or none when the server can't be read. */
async function senderRows(env) {
  let listed = []
  try {
    listed = openspot.blocks(await (await call("/senders", env)).text()).filter((block) => block.item)
    await keepSenders(listed.length > 0, env)
  } catch {}
  const now = new Date()
  return [
    { frame: "" },
    { box: "list", role: "list", new: "add" },
    { button: "revoke", title: "Revoke", shortcut: "cmd+backspace", scope: "item", confirm: "Revoking the sender." },
    ...listed.flatMap((sender) => [
      { item: sender.item, parent: "list", title: sender.item, detail: lastSent(sender.used, now), "data.name": sender.item },
      { field: "notify", parent: sender.item, type: "bool", title: "Notify", value: sender.notify === "false" ? "false" : "true" },
    ]),
  ]
}

/** The form that asks for the name of a new sender. */
function nameForm() {
  return [
    { form: "add", title: "Add a Sender", wait: "Adding the sender" },
    { field: "name", title: "Name", placeholder: "Such as CI or Home server", required: "true" },
    { button: "add", title: "Add" },
  ]
}

/** The form that shows a new sender's command once, with its token in it, and copies it. */
function tokenForm(name, url) {
  return [
    { form: "copy", title: `Send alerts as ${name}` },
    { field: "command", title: "Copy it now. It holds the token and shows only once.", value: `curl -d 'title=${exampleTitle}' ${url}`, readonly: "true" },
    { button: "copy", title: "Copy Command", shortcut: "cmd+return" },
  ]
}

export default {
  async show(input, env) {
    return frame(input, env)
  },
  async every(input, env) {
    return frame(input, env, true)
  },
  async send(input, env) {
    const { alert, lasts } = given(input)
    const now = Date.now()
    const alerts = await waiting(env, now)
    const id = input.id || newID()
    const old = byID(alerts, id)
    const waits = buttonsOf(alert).length > 0
    const due = lasts ? now + lasts * 1000 : old && buttonsOf(old).length > 0 === waits ? old.due : now + (waits ? askTime : tellTime) * 1000
    const fresh = { ...alert, id, due }
    const others = alerts.filter((one) => one !== old)
    if (old && buttonsOf(old).length > 0 === waits) {
      await keep(env, alertsKey, alerts.map((one) => (one === old ? fresh : one)))
      return { id }
    }
    if (old) {
      await keep(env, alertsKey, placed(others, fresh))
      return { id }
    }
    let room = others
    if (room.length >= limit) {
      const oldest = waits ? room.find((one) => !buttonsOf(one).length) : undefined
      if (!oldest) throw new Error(`${limit} alerts already wait. Try again when one has left.`)
      room = room.filter((one) => one !== oldest)
    }
    await keep(env, alertsKey, placed(room, fresh))
    const answers = await kept(env, answersKey, {})
    if (answers[id]) {
      delete answers[id]
      await keep(env, answersKey, answers)
    }
    await remember(fresh, waits ? "Waiting" : null, "bell.badge", env)
    await tell(fresh, env)
    return { id }
  },
  async answer(input, env) {
    const id = input.id
    if (byID(await waiting(env, Date.now()), id)) throw new Error(`The alert ${id} still waits for an answer.`)
    return (await kept(env, answersKey, {}))[id] || { status: "closed" }
  },
  async close(input, env) {
    const alert = byID(await waiting(env, Date.now()), input.id)
    if (!alert) throw new Error(`No alert waits with the id ${input.id}.`)
    await end(alert, { status: "closed" }, "Closed", env)
  },
  async list(input, env) {
    return { id: (await waiting(env, Date.now())).filter((alert) => !alert.remote).map((alert) => alert.id) }
  },
  async choose(input, env) {
    const alert = await pressed(input, env)
    const button = alert && buttonsOf(alert).find((one) => one.id === input["openspot.item.data.button"])
    if (!button) return
    if (alert.form) return formOf(shown(alert, Date.now()), button, env)
    await end(alert, { button: button.id }, `You chose ${button.title}`, env)
  },
  async dismiss(input, env) {
    const alert = await pressed(input, env)
    if (alert) await end(alert, { status: "closed" }, "Dismissed", env)
  },
  async save(input, env) {
    const asking = await kept(env, askingKey, null)
    const alert = asking && (await waiting(env, Date.now())).find((one) => keyOf(one) === asking.alert)
    if (!alert) return
    const fields = Object.fromEntries(Object.entries(input).filter(([key]) => !key.startsWith("openspot.")).map(([key, value]) => [key, [].concat(value).join("\n")]).filter(([, value]) => value !== ""))
    await end(alert, { button: asking.button, ...fields }, `You chose ${asking.title}`, env)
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
  async add(input, env) {
    const name = (input.name || "").trim()
    if (!name) return nameForm()
    const answer = await call("/senders", env, "POST", lines({ name }))
    const token = openspot.blocks(await answer.text())[0]?.token
    if (!token) throw new Error(`The server gave no token for ${name}.`)
    await keepSenders(true, env)
    return tokenForm(name, `${answer.url.replace(/\/senders$/, "")}/${token}`)
  },
  async copy(input, env) {
    await env.clipboard.copy(undefined, { stdin: input.command })
  },
  async revoke(input, env) {
    await call(`/senders/${part(input["openspot.item"])}`, env, "DELETE")
  },
  async notify(input, env) {
    await call(`/senders/${part(input["openspot.item.data.name"])}`, env, "POST", lines({ notify: input["openspot.value"] === "true" }))
  },
}
