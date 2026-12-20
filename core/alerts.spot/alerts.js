/** The alerts that programs send with `openspot alert`. The card shows a page for each alert that waits on the panel,
 * in the order `openspot alert list` gives, and takes no room when none waits. A page is the default view of the
 * alert's words and buttons, or the sender's own view, never a mix. Return presses the main button and ⌫ the other
 * one, or Dismiss on an alert that only tells, and the hint says the time left and who it is from. A button of an
 * alert with a form opens the form, and Save answers with its fields. The sheet lists the same alerts, or, with none,
 * says how to send one. An alert that arrives while the card is off the panel shows a notification, whose click opens
 * the sheet, and the Timeline keeps each alert and how it ended. Its Settings list the senders of your account, which
 * send alerts from anywhere: Add names one and shows its token once, ⌘⌫ revokes one, and each has a Notify switch. */

/** The cache key of what the spot remembers of each alert it has seen, by id. */
const seenKey = "seen"

/** The cache key of the alert and the button whose form is open. */
const askingKey = "asking"

/** The words of a button that dismisses an alert that only tells. */
const dismissTitle = "Dismiss"

/** The words of the alert that a new sender's command sends. */
const exampleTitle = "Hello from curl"

/** The alerts that `openspot alert list` printed, each with its buttons in order. */
async function pending(env) {
  return openspot.blocks(await env.alert.list()).map((block) => ({
    ...block,
    waits: block.waits === "true",
    question: block.question === "true",
    notify: block.notify === "true",
    buttons: Object.keys(block).filter((key) => key.startsWith("button.")).map((key) => {
      const id = key.slice("button.".length)
      return { id, title: block[key], shortcut: block[`shortcut.${id}`] }
    }),
  }))
}

/** A value kept in the spot's cache, or the fallback. */
async function kept(env, key, fallback) {
  const text = (await env.cache.get(key).catch(() => null))?.value
  try {
    return text ? JSON.parse(text) : fallback
  } catch {
    return fallback
  }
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
    action: "answer",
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
    return { ...own, action: "answer", shortcut: keys[name], close: "false", "data.alert": id, "data.button": name }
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

/** The sheet with no alert: what an alert is, how to send one, and a button that copies an example. */
function emptyPage() {
  const facts = [
    ["terminal", "terminal", "From Terminal or a script", "openspot alert \"Done\""],
    ["ask", "questionmark.bubble", "Ask with buttons", "Add --approve, and the command waits for your answer"],
    ["anywhere", "cloud", "From anywhere", "Add a sender, then send with curl"],
    ["away", "bell", "When the card is off the panel", "A notification brings you here"],
  ]
  return [
    { frame: "", class: "gap-0" },
    { box: "head", class: "gap-1.5 px-1.5 pt-2", children: [
      { text: "title", class: "font-heading", value: "Nothing waiting" },
      { text: "line", class: "font-subheading text-secondary", value: "Programs ask or tell you here." },
    ] },
    { box: "facts", class: "gap-4 px-1.5 pt-4", children: facts.map(([id, icon, title, detail]) => (
      { box: id, class: "flex-row items-center gap-3", children: [
        { picture: `${id}-icon`, class: "size-4 shrink-0 text-accent", value: icon },
        { box: `${id}-words`, class: "grow", children: [
          { text: `${id}-title`, value: title },
          { text: `${id}-detail`, class: "font-detail text-secondary", value: detail },
        ] },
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

/** Whether the Alerts card is on the panel. */
async function onPanel(env) {
  const listed = openspot.blocks(await env.panel.list().catch(() => ""))
  return listed.find((spot) => spot.item === "alerts")?.panel === "true"
}

/** Whether the panel is open. */
async function panelOpen(env) {
  return openspot.blocks(await env.panel.state().catch(() => ""))[0]?.open === "true"
}

/** How an alert that left ended: the answer the spot gave, its time running out, or a close. */
function outcome(alert, now) {
  if (alert.answer) return alert.answer
  return alert.due <= now.getTime() ? "The time ran out" : "Closed"
}

/** Keeps a Timeline entry for each alert that arrives and each that leaves, with how it ended, and shows a
 * notification for one that arrives while the card is off the panel, or from a sender that notifies while the panel
 * is closed. */
async function keep(alerts, now, isChange, env) {
  const seen = await kept(env, seenKey, {})
  const ids = new Set(alerts.map((alert) => alert.item))
  const arrived = alerts.filter((alert) => !seen[alert.item])
  const left = Object.entries(seen).filter(([id]) => !ids.has(id))
  if (!arrived.length && !left.length) return
  for (const alert of arrived) {
    seen[alert.item] = { title: alert.title, from: alert.from, due: now.getTime() + Number(alert.left) * 1000 }
    await env.timeline.add({ text: alert.title, title: alert.title, detail: alert.from ? `From ${alert.from}` : "Waiting", icon: "bell.badge", key: alert.item }).catch(() => {})
  }
  for (const [id, alert] of left) {
    delete seen[id]
    const detail = [alert.from ? `From ${alert.from}` : null, outcome(alert, now)].filter(Boolean).join(" · ")
    await env.timeline.add({ text: alert.title, title: alert.title, detail, icon: "bell", key: id }).catch(() => {})
  }
  await env.cache.set(seenKey, JSON.stringify(seen))
  if (!isChange || !arrived.length) return
  const notified = !(await onPanel(env)) ? arrived : (await panelOpen(env)) ? [] : arrived.filter((alert) => alert.notify)
  const first = notified[0]
  if (first) await env.notify(first.title, { detail: first.from ? `From ${first.from}` : undefined }).catch(() => {})
}

/** Remembers how the spot answered an alert, for its Timeline entry. */
async function remember(id, answer, env) {
  const seen = await kept(env, seenKey, {})
  if (!seen[id]) return
  seen[id].answer = answer
  await env.cache.set(seenKey, JSON.stringify(seen))
}

/** The form of an alert, which Save sends with the pressed button. */
async function formOf(alert, button, env) {
  await env.cache.set(askingKey, JSON.stringify({ alert: alert.item, button: button.id, title: button.title }))
  return `form=save\ntitle=${alert.title.replace(/\n/g, " ")}\n${alert.detail ? `detail=${alert.detail.replace(/\n/g, " ")}\n` : ""}\n${alert.form}`
}

/** The frame of the card or the sheet, after keeping what arrived and left. */
async function frame(input, env, isChange) {
  const now = new Date()
  const alerts = await pending(env)
  await keep(alerts, now, isChange, env)
  if (!alerts.length && (await sheetShows(input, env))) return emptyPage()
  return stackFrame(alerts)
}

/** The senders of your account as the rows of the Senders setting, each with its notify switch, or none when the
 * server can't be read. */
async function senderRows(env) {
  const listed = openspot.blocks(await env.alert.senderList().catch(() => ""))
  return [
    { frame: "" },
    { box: "list", role: "list", new: "add" },
    { button: "revoke", title: "Revoke", shortcut: "cmd+backspace", scope: "item", confirm: "Revoking the sender." },
    ...listed.flatMap((sender) => [
      { item: sender.item, parent: "list", title: sender.item, detail: sender.used ? "Has sent alerts" : "Hasn't sent yet", icon: "paperplane", "data.name": sender.item },
      { field: "notify", parent: sender.item, type: "bool", title: "Notify", value: sender.notify === "false" ? "false" : "true" },
    ]),
  ]
}

/** The form that asks for the name of a new sender. */
function nameForm() {
  return [
    { form: "add", title: "Add a Sender", wait: "Adding the sender" },
    { field: "name", title: "Name", placeholder: "CI", required: "true" },
  ]
}

/** The form that shows a new sender's token once, and copies a command that sends an alert with it. */
function tokenForm(name, token, url) {
  return [
    { form: "copy", title: `Send alerts as ${name}` },
    { field: "token", title: "Token", value: token, readonly: "true" },
    { field: "command", title: "Command", value: `curl -d 'title=${exampleTitle}' ${url}`, readonly: "true" },
    { button: "copy", title: "Copy Command", shortcut: "cmd+return" },
  ]
}

export default {
  async show(input, env) {
    return frame(input, env, false)
  },
  async every(input, env) {
    return frame(input, env, false)
  },
  async "openspot.alert.change"(input, env) {
    return frame(input, env, true)
  },
  async answer(input, env) {
    const id = input["openspot.item.data.alert"]
    const pressed = input["openspot.item.data.button"]
    const alert = (await pending(env)).find((one) => one.item === id)
    const button = alert?.buttons.find((one) => one.id === pressed)
    if (!button) return
    if (alert.form) return formOf(alert, button, env)
    await env.alert.answer(id, pressed)
    await remember(id, `You chose ${button.title}`, env)
  },
  async dismiss(input, env) {
    const id = input["openspot.item.data.alert"]
    await env.alert.close(id)
    await remember(id, "Dismissed", env)
  },
  async senders(input, env) {
    return senderRows(env)
  },
  async delivery() {
    return [
      { frame: "" },
      { box: "list", role: "list" },
      { item: "mac", parent: "list", title: "This Mac", detail: "Every minute", icon: "laptopcomputer" },
    ]
  },
  async add(input, env) {
    const name = (input.name || "").trim()
    if (!name) return nameForm()
    const added = openspot.blocks(await env.alert.senderAdd(name))[0] || {}
    return tokenForm(name, added.token, added.url)
  },
  async copy(input, env) {
    await env.clipboard.copy(undefined, { stdin: input.command })
  },
  async revoke(input, env) {
    await env.alert.senderRemove(input["openspot.item"])
  },
  async notify(input, env) {
    await env.alert.senderNotify(input["openspot.item.data.name"], input["openspot.value"] === "true" ? "on" : "off")
  },
  async save(input, env) {
    const asking = await kept(env, askingKey, null)
    if (!asking) return
    const fields = Object.fromEntries(Object.entries(input).filter(([key]) => !key.startsWith("openspot.")).map(([key, value]) => [key, [].concat(value).join("\n")]))
    await env.alert.answer(asking.alert, asking.button, fields)
    await remember(asking.alert, `You chose ${asking.title}`, env)
  },
}
