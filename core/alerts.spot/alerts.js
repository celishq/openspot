/** The alerts that programs add with `openspot spot run alerts add`, and that spots that bind Alerts add with
 * `alerts.add`. An add that asks keeps its call open until the alert ends, then answers with the button and the fields,
 * or ends with exit code 4 when closed and 5 when its time ran out. An ask from this Mac shows only while its call
 * waits, so it leaves when Openspot quits, and its sender adds it again. Alerts keeps each other alert in its cache until it ends,
 * and emits `answered`. An add with the id of an alert that waits changes it in place, and waits for the same answer. The card shows a page for each alert, an ask before a
 * tell, and takes no room when none waits. A page that asks is a head line of its sender, after its icon when it sends
 * one, and its time in a pill, then its question and its buttons, or the sender's own view under the head line. An
 * alert that names no sender shows its question or title on the head line, beside its time. A tell is its head
 * line and its title, with no button.
 * ⌘ Return presses the main button and ⌫ the other one, or dismisses an alert that only tells, and Return opens the sheet. On an alert with a form,
 * ⌘ Return opens the alert's own page, whose fields keep what you type and whose main button answers with them. Return on the card opens the page of the shown alert, over the list when more wait. The sheet is the page of the only
 * alert, or lists the asks, then the tells, each with its time; Return on one opens its page, and the buttons of
 * the selected one show at the sheet's foot. An answer in the sheet goes on to the next alert, and the last one closes it; with none, it shows what an alert can do and how to send one. An alert that arrives while the card is off the panel shows a notification, whose click opens
 * the sheet, and the Timeline keeps each alert and how it ended. Its Settings list the channels this Mac made, which
 * take alerts from anywhere: + names one and shows its command once, − or ⌘⌫ removes one, and each has a Notify switch.
 * The spot keeps the list in its data folder, since no server knows which channels are yours. An answer names the version of the alert you saw, and one
 * that the channel refuses says why: the alert changed, and shows again, or its sender removed it. */

// Alert

/** The cache key of the alerts that wait, in the order the card shows them. */
const alertsKey = "alerts"

/** The cache key of what you typed in the fields of each alert, by its card id. */
const draftsKey = "drafts"

/** The most alerts that wait at once. */
const limit = 20

/** How long an ask and a tell stay without a timeout, and the longest timeout, in seconds. */
const askTime = 3600
const tellTime = 86400
const longest = 86400

/** The most buttons of an alert. */
const buttonLimit = 3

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

/** The last change of the channels or of the outbox, which the next one waits for, so that none is lost. */
let lastChange = Promise.resolve()

/** Runs a change after the ones before it. */
function inTurn(change) {
  const next = lastChange.then(change)
  lastChange = next.catch(() => {})
  return next
}

/** The alerts that wait, without each ask from this Mac whose call has ended. */
async function keptAlerts(env) {
  return (await kept(env, alertsKey, [])).filter((alert) => alert.channel || !isAsk(alert) || callers.has(alert.id))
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
  return pressed.map((button, index) => ({ ...button, role: index === pressed.length - 1 ? "main" : index === 0 ? "cancel" : "other" }))
}

/** Whether an alert asks, since it has a button. Any other alert tells. */
function isAsk(alert) {
  return buttonsOf(alert).length > 0
}

/** The key of an alert, which is its card's id: its channel, or `local` for one from this Mac, and its own id. */
function keyOf(alert) {
  return `${alert.channel ?? "local"}.${alert.id}`
}

/** The alert with the id, which a program on this Mac sent. */
function byID(alerts, id) {
  return alerts.find((alert) => !alert.channel && alert.id === id)
}

/** The alert that `add` was given, or why it can't show. */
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
  if (!isAsk(alert)) return [...alerts, alert]
  const first = alerts.findIndex((one) => !isAsk(one))
  return first < 0 ? [...alerts, alert] : [...alerts.slice(0, first), alert, ...alerts.slice(first)]
}

/** Ends each alert whose time ran out, and gives the ones that wait. */
async function waiting(env, now) {
  for (const alert of await keptAlerts(env)) if (alert.due <= now) await end(alert, { status: "timeout", fields: {} }, "The time ran out", env)
  return keptAlerts(env)
}

/** Adds a Timeline entry of an alert that arrived or ended. */
async function remember(alert, words, icon, env) {
  const detail = [alert.from ? `From ${alert.from}` : null, words].filter(Boolean).join(" · ")
  await env.timeline.add({ text: alert.title, title: alert.title, detail, icon, key: alert.id }).catch(() => {})
}

/** Whether the Alerts card is on the panel. */
async function onPanel(env) {
  const listed = openspot.blocks(await env.panel.list().catch(() => ""))
  return listed.find((spot) => spot.item === "alerts")?.panel === "true"
}

/** Shows a notification of an alert that arrived while the card is off the panel, or always when it must. */
async function notify(alert, env, always = false) {
  if (!always && (await onPanel(env))) return
  await env.notify(alert.title, { detail: alert.from ? `From ${alert.from}` : undefined }).catch(() => {})
}

/** Whether the panel is open. */
async function panelOpen(env) {
  return openspot.blocks(await env.panel.state().catch(() => ""))[0]?.open === "true"
}

// Answer

/** The calls of `add` that wait for the answer of each alert, by its id. */
const callers = new Map()

/** The exit code of a call that waits for an alert that was closed, and of one whose time ran out. */
const closedCode = 4
const timeoutCode = 5

/** Ends each call of `add` that waits for the alert with the id: with the button and the fields, or with exit code 4 or 5. */
function settle(id, answer) {
  const waiting = callers.get(id) || []
  callers.delete(id)
  const timedOut = answer.status === "timeout"
  for (const { resolve, reject } of waiting) {
    if (answer.button) resolve({ button: answer.button, ...answer.fields })
    else reject(Object.assign(new Error(timedOut ? `The time of the alert ${id} ran out.` : `The alert ${id} was closed.`), { code: timedOut ? timeoutCode : closedCode }))
  }
}

/** A promise of the answer of the alert with the id, which `settle` keeps. */
function answerOf(id) {
  return new Promise((resolve, reject) => callers.set(id, [...(callers.get(id) || []), { resolve, reject }]))
}

/** The fields of an answer as lines of `name=value`. */
function fieldLines(fields) {
  return Object.entries(fields || {}).map(([name, value]) => `${name}=${value}`).join("\n")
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

/** The fields of an alert's form that a press or a change sent, each by its name. */
function sentFields(alert, input) {
  const prefix = `${keyOf(alert)}.field.`
  return Object.fromEntries(Object.entries(input).filter(([key]) => key.startsWith(prefix)).map(([key, value]) => [key.slice(prefix.length), [].concat(value).join("\n")]))
}

/** The fields of an alert's form that a press sent, over what you typed before, with no empty one. */
function typed(alert, input, drafts) {
  return Object.fromEntries(Object.entries({ ...(drafts[keyOf(alert)] || {}), ...sentFields(alert, input) }).filter(([, value]) => value !== ""))
}

/** Whether a required field of an alert's form is empty, so its main button waits. */
function lacksField(alert) {
  return alert.form ? openspot.blocks(alert.form).some((block) => block.field !== undefined && block.required === "true" && !alert.draft[block.field]) : false
}

/** The alert that a card's button names. */
async function pressed(input, env) {
  const key = input["openspot.item.data.alert"]
  return (await waiting(env, Date.now())).find((alert) => keyOf(alert) === key)
}

/** Ends an alert that still waits: it leaves the card, its answer goes to its waiting calls or through the outbox to its
 * channel, the spots that bind Alerts hear it, and the Timeline says how it ended. A channel ends its own when the time
 * runs out, and an answer that a channel refuses counts for nothing. */
async function end(alert, answer, words, env) {
  const alerts = await keptAlerts(env)
  const left = alerts.filter((one) => keyOf(one) !== keyOf(alert))
  if (left.length === alerts.length) return
  const isSent = alert.channel && answer.status !== "timeout"
  if (isSent) await changeOutbox(env, (outbox) => ({ ...outbox, [keyOf(alert)]: { alert, answer: wire(answer) } }))
  await keep(env, alertsKey, left)
  await dropDraft(alert, env)
  if (!alert.channel) settle(alert.id, answer)
  const refusal = isSent ? await sendAnswer(keyOf(alert), env) : undefined
  if (refusal === "changed") await readChannels(env)
  if (refusal) return
  await announce(alert, answer, env)
  await remember(alert, words, "bell", env)
}

// Channels

/** The file of the spot's data folder that keeps the channels this Mac made. */
const channelsFile = "channels.json"

/** The words of the alert that a new channel's command sends. */
const exampleTitle = "Hello from curl"

/** The address of Openspot's api, which keeps your channels and their alerts. */
const api = "https://api.openspot.sh/alerts"

/** A call to the api, signed as your account, that gives back its answer or throws with the server's reason. */
async function callChannel(path, env, method = "GET", body) {
  const answer = await env.fetch(api + path, { method, body, headers: body ? { "Content-Type": "text/plain; charset=utf-8" } : {}, authorize: true })
  if (answer.ok || answer.status === 404 || answer.status === 409) return answer
  const why = await answer.json().then((refusal) => refusal.error, () => "")
  throw new Error(why || `The server answered ${answer.status}.`)
}

/** Lines of `key=value`, each new line in a value written as `\n`. */
function lines(values) {
  return Object.entries(values).map(([key, value]) => `${key}=${String(value).replace(/\n/g, "\\n")}\n`).join("")
}

/** A part of a path, such as the id of a channel. */
function part(name) {
  return encodeURIComponent(name)
}

/** The channels this Mac made, in order, each with its id, its name and whether it notifies. */
async function channels(env) {
  const text = await env.file.read(channelsFile).catch(() => "")
  return text.trim() ? JSON.parse(text) : []
}

/** Keeps the channels as `change` gives them. */
function changeChannels(env, change) {
  return inTurn(async () => env.file.write(channelsFile, { stdin: JSON.stringify(change(await channels(env))) }))
}

/** How long ago a channel last took an alert, such as `Sent 2 h ago`, or `Never sent`. */
function lastSent(used, now) {
  return used ? `Sent ${ago(now - Date.parse(used))}` : "Never sent"
}

/** What a row says of a channel: when it last took an alert, or that it is gone or can't be read. */
async function channelDetail(channel, env, now) {
  try {
    const answer = await callChannel(`/channels/${part(channel.id)}`, env)
    return answer.ok ? lastSent(openspot.blocks(await answer.text())[0]?.used, now) : "Not on the server"
  } catch {
    return "Can't be read now"
  }
}

/** The rows of the Channels setting, each with when it last took an alert and its notify switch. */
async function channelRows(env) {
  const now = Date.now()
  const rows = await Promise.all((await channels(env)).map(async (channel) => ({ channel, detail: await channelDetail(channel, env, now) })))
  return [
    { frame: "" },
    { box: "list", role: "list", new: "channel-add" },
    { button: "channel-add", title: "Add a Channel…", scope: "spot" },
    { button: "channel-remove", title: "Remove", shortcut: "cmd+backspace", scope: "item", confirm: "Removing the channel." },
    ...rows.flatMap(({ channel, detail }) => [
      { item: channel.id, parent: "list", title: channel.name, detail, "data.channel": channel.id },
      { field: "channel-notify", parent: channel.id, type: "bool", title: "Notify", value: String(channel.notify) },
    ]),
  ]
}

/** The form that asks for the name of a new channel. */
function nameForm() {
  return [
    { form: "channel-add", title: "Add a Channel", wait: "Adding the channel" },
    { field: "name", title: "Name", placeholder: "Such as Deploys or Home server", required: "true" },
    { button: "channel-add", title: "Add" },
  ]
}

/** The form that shows a new channel's command once, with its token in it, and copies it. */
function tokenForm(name, url) {
  return [
    { form: "copy", title: `${name} can take alerts` },
    { field: "command", title: "Copy it now: it shows only once.", value: `curl -d 'title=${exampleTitle}' ${url}`, readonly: "true" },
    { button: "copy", title: "Copy Command", shortcut: "cmd+return" },
  ]
}

// Channel alerts

/** The cache key of the timer of the next slow read, as its id and its time. */
const readTimerKey = "read-timer"

/** The seconds between two reads of the server while the panel is closed and an alert of the server asks. */
const slowRead = 900

/** An alert of a channel, from an item of its pending alerts. */
function channelAlert(block, channel) {
  const alert = Object.fromEntries(["title", "detail", "icon", "approve", "reject", "form", "view"].map((key) => [key, block[key] || undefined]))
  return { ...alert, id: block.item, channel: channel.id, from: channel.name, version: block.version, notify: channel.notify, due: Date.parse(block.due), at: Date.now() }
}

/** The pending alerts of a channel, none when the server has no such channel, or null when it can't be read. */
async function readChannel(channel, env) {
  try {
    const answer = await callChannel(`/channels/${part(channel.id)}`, env)
    if (!answer.ok) return []
    return openspot.blocks(await answer.text()).filter((block) => block.item && block.title && block.due).map((block) => channelAlert(block, channel))
  } catch {
    return null
  }
}

/** The alerts on the card once the `listed` ones of the channels take the place of the ones they had, with the ones that
 * arrived and the ones that are gone. An `unread` channel keeps its alerts. */
function merged(alerts, listed, unread) {
  const old = (alert) => alerts.find((one) => keyOf(one) === keyOf(alert))
  const fresh = new Map(listed.map((alert) => [keyOf(alert), { ...alert, at: old(alert)?.at ?? alert.at }]))
  const arrived = [...fresh.values()].filter((alert) => !old(alert))
  const gone = alerts.filter((alert) => alert.channel && !unread.has(alert.channel) && !fresh.has(keyOf(alert)))
  const stay = alerts.filter((alert) => !gone.includes(alert)).map((alert) => fresh.get(keyOf(alert)) ?? alert)
  return { next: arrived.reduce((all, alert) => placed(all, alert), stay), arrived, gone }
}

/** Reads each channel at once, sends the outbox, and puts the alerts of the channels on the card. */
async function readChannels(env) {
  const all = await channels(env)
  if (!all.length && !(await keptAlerts(env)).some((alert) => alert.channel)) return
  const answers = await Promise.all(all.map((channel) => readChannel(channel, env)))
  const unread = new Set(all.filter((_, index) => !answers[index]).map((channel) => channel.id))
  const answered = await sendOutbox(unread, env)
  const listed = answers.flatMap((alerts) => alerts ?? []).filter((alert) => alert.due > Date.now() && !answered.has(keyOf(alert)))
  const alerts = await keptAlerts(env)
  const { next, arrived, gone } = merged(alerts, listed, unread)
  if (JSON.stringify(next) !== JSON.stringify(alerts)) await keep(env, alertsKey, next)
  await keepReading(env)
  await report(arrived, gone, env)
}

/** Adds the alerts that arrived and the ones that are gone to the Timeline, and notifies of one that arrived. */
async function report(arrived, gone, env) {
  for (const alert of gone) {
    await dropDraft(alert, env)
    await remember(alert, "Removed", "bell", env)
  }
  for (const alert of arrived) await remember(alert, isAsk(alert) ? "Waiting" : null, "bell.badge", env)
  const notified = arrived.find((alert) => alert.notify)
  if (notified && !(await panelOpen(env))) return notify(notified, env, true)
  if (arrived.length) await notify(arrived[0], env)
}

/** Keeps one timer that reads the server in `slowRead` seconds while an alert of the server asks, and none otherwise. */
async function keepReading(env) {
  const asks = (await keptAlerts(env)).some((alert) => alert.channel && isAsk(alert))
  const timer = await kept(env, readTimerKey, null)
  if (asks && timer?.at > Date.now()) return
  if (timer) await env.timer.remove(timer.id).catch(() => "")
  if (!asks) return timer ? keep(env, readTimerKey, null) : undefined
  const at = Math.ceil(Date.now() / 1000 + slowRead) * 1000
  const id = String(await env.timer.add(new Date(at).toISOString().replace(".000Z", "Z"), "read")).trim()
  await keep(env, readTimerKey, { id, at })
}

// Outbox

/** The cache key of the outbox: each answer that its channel has not taken yet, with its alert, by the alert's key. */
const outboxKey = "outbox"

/** What a refused answer says, by the reason of the channel. An answer that came before counts as sent, and to close an
 * alert that is already gone needs no words. */
const refusals = {
  changed: (alert) => `${alert.from} changed this alert, so your answer wasn't sent.`,
  removed: (alert) => `${alert.from} removed this alert, so your answer wasn't sent.`,
  timeout: () => "The time of this alert ran out, so your answer wasn't sent.",
}

/** The answer of an alert as the server takes it: the button and each field, or the status. */
function wire(answer) {
  return answer.button ? { button: answer.button, ...answer.fields } : { status: answer.status }
}

/** Keeps the outbox as `change` gives it. */
function changeOutbox(env, change) {
  return inTurn(async () => keep(env, outboxKey, change(await kept(env, outboxKey, {}))))
}

/** The sends under way, by the key of their alert, so that two reads never send one answer twice. */
const sending = new Map()

/** Sends the answer in the outbox to the alert with the key, and gives the reason when its channel refused it. */
function sendAnswer(key, env) {
  if (!sending.has(key)) sending.set(key, deliver(key, env).finally(() => sending.delete(key)))
  return sending.get(key)
}

/** Posts an answer of the outbox, which leaves it once its channel took or refused it, and stays when the channel can't be reached. */
async function deliver(key, env) {
  const { alert, answer } = (await kept(env, outboxKey, {}))[key] ?? {}
  if (!alert) return
  const reply = await callChannel(`/channels/${part(alert.channel)}/${part(alert.id)}/answer?version=${alert.version}`, env, "POST", lines(answer)).catch(() => null)
  if (!reply) return
  const refusal = await refusalOf(reply, answer)
  await changeOutbox(env, ({ [key]: _, ...others }) => others)
  if (refusal) await refuse(alert, refusal, env)
  return refusal
}

/** Sends each answer of the outbox but those of the `unread` channels, and gives the keys of the alerts that have an answer. */
async function sendOutbox(unread, env) {
  const answered = new Set()
  for (const [key, { alert }] of Object.entries(await kept(env, outboxKey, {}))) {
    if (unread.has(alert.channel) || !(await sendAnswer(key, env))) answered.add(key)
  }
  return answered
}

/** Why a channel's reply refuses an answer, if it does. */
async function refusalOf(reply, answer) {
  if (reply.ok) return
  const { reason } = await reply.json().catch(() => ({}))
  const refusal = reply.status === 404 ? "removed" : reason
  const counts = refusal === "answered" || (answer.status === "closed" && refusal !== "changed")
  return counts || !refusals[refusal] ? undefined : refusal
}

/** Says why the answer to an alert wasn't sent. */
async function refuse(alert, refusal, env) {
  const words = refusals[refusal](alert)
  await env.notify(words, { detail: alert.title }).catch(() => {})
  await remember(alert, words, "bell", env)
}

// Drawn alert

/** An alert as the card and the sheet draw it: its key, what you typed in its fields, its buttons, its seconds left and its time. */
function drawn(alert, drafts, now) {
  const one = { ...alert, key: keyOf(alert), draft: drafts[keyOf(alert)] || {}, buttons: buttonsOf(alert), left: Math.max(0, Math.ceil((alert.due - now) / 1000)) }
  return { ...one, time: timeOf(one, now) }
}

/** A count of minutes in words, such as `9 min`, `2 h` or `3 d`, its hours and days rounded by `round`. */
function minutesWords(minutes, round) {
  if (minutes < 60) return `${minutes} min`
  if (minutes < 60 * 24) return `${round(minutes / 60)} h`
  return `${round(minutes / (60 * 24))} d`
}

/** How long ago a span of milliseconds began, such as `2 min ago`, or `just now`. */
function ago(ms) {
  const minutes = Math.max(0, Math.floor(ms / 60000))
  return minutes < 1 ? "just now" : `${minutesWords(minutes, Math.floor)} ago`
}

/** The time of an alert: what is left of an ask, such as `9 min`, or `<1 min` in its last minute, which stays true
 * until the next reprint, or the age of a tell, such as `2 min ago`. */
function timeOf(alert, now) {
  if (!isAsk(alert)) return ago(now - (alert.at ?? now))
  return alert.left < 60 ? "<1 min" : minutesWords(Math.ceil(alert.left / 60), Math.ceil)
}

/** The time of an alert in the sheet, which says that an ask's is what is left, such as `9 min left`. */
function sheetTime(alert) {
  return isAsk(alert) ? `${alert.time} left` : alert.time
}

/** Whether an ask is in its last minute, when its time shows in the warning colour. */
function lastMinute(alert) {
  return isAsk(alert) && alert.left < 60
}

/** Who sent an alert and its detail, such as `CI · 14 commits`. */
function senderLine(alert) {
  return [alert.from, alert.detail].filter(Boolean).join(" · ") || undefined
}

/** The places that draw an alert: the suffix of its ids there, the key of each button by its role, the classes of a button
 * and of Dismiss, whether a press there comes from the sheet, and whether the fields of a form show there. On the card,
 * Dismiss shows only in the hint. */
const places = {
  card: { suffix: "", keys: { main: "cmd+return", cancel: "backspace", dismiss: "backspace" }, button: "grow", dismiss: "hidden hint:flex", inSheet: false, showsForm: false },
  row: { suffix: ".entry", keys: { main: "cmd+return", dismiss: "cmd+return" }, button: "grow", dismiss: "grow", inSheet: true, showsForm: false },
  page: { suffix: ".page", keys: { main: "cmd+return", dismiss: "cmd+return" }, inSheet: true, showsForm: true },
}

/** The id of an alert's blocks at a place, since its card and its page can share a frame. */
function idAt(place, alert) {
  return alert.key + place.suffix
}

/** The words of the card's button that opens the page of an alert with a form, and of a row that opens its page. */
const answerTitle = "Answer…"

/** The words of a button that dismisses an alert that only tells. */
const dismissTitle = "Dismiss"

/** What a button of an alert sends, and whether it is on the sheet. */
function buttonData(alert, button, place) {
  return { action: "choose", close: "false", "data.alert": alert.key, "data.button": button.id, "data.sheet": place.inSheet ? "true" : undefined }
}

/** The button of an alert with a form where its fields don't show, which opens its page in place of the buttons that
 * send the fields. */
function answerBlock(alert, parent, place) {
  return { button: `${idAt(place, alert)}.answer`, parent, class: "grow bg-accent", title: answerTitle, action: `route push ${alert.key}`, shortcut: place.keys.main, close: "false" }
}

/** Whether a button of an alert sends fields that don't show at the place, which leaves it out. */
function waitsForPage(alert, button, place) {
  return Boolean(alert.form) && !place.showsForm && button.role !== "cancel"
}

/** The buttons that answer an alert at a place, the main one last, and first on its page. An alert that only tells has
 * Dismiss. */
function answerButtons(alert, parent, place) {
  const id = idAt(place, alert)
  if (!isAsk(alert)) return [{ button: `${id}.dismiss`, parent, class: place.dismiss, title: dismissTitle, shortcut: place.keys.dismiss, ...buttonData(alert, {}, place) }]
  const blocks = alert.buttons.filter((button) => !waitsForPage(alert, button, place)).map((button) => {
    const isMain = button.role === "main"
    const style = [place.button, isMain ? "bg-accent" : null, isMain && lacksField(alert) ? "opacity-40" : null].filter(Boolean).join(" ") || undefined
    return { button: `${id}.${button.id}`, parent, class: style, title: button.title, shortcut: place.keys[button.role], ...buttonData(alert, button, place) }
  })
  if (place === places.page) return [blocks.at(-1), ...blocks.slice(0, -1)]
  return alert.form ? [...blocks, answerBlock(alert, parent, place)] : blocks
}

/** The kinds of block that the view of an alert takes, since `openspot.blocks` keeps no order of keys. */
const viewKinds = ["button", "picture", "number", "text", "box"]

/** The sender's own view of an alert, its ids made its own, with each of its buttons answering by its key. */
function ownView(alert, parent, place) {
  const id = idAt(place, alert)
  const buttons = Object.fromEntries(alert.buttons.map((button) => [button.id, button]))
  const blocks = openspot.blocks(alert.view).flatMap((block) => {
    const kind = viewKinds.find((word) => block[word] !== undefined)
    const { [kind]: name, parent: inner, ...rest } = block
    const own = { [kind]: `${id}.${name}`, parent: inner ? `${id}.${inner}` : parent, ...rest }
    if (kind !== "button") return [own]
    const button = buttons[name]
    if (waitsForPage(alert, button, place)) return []
    return [{ ...own, shortcut: place.keys[button.role], ...buttonData(alert, button, place) }]
  })
  return alert.form && !place.showsForm ? [...blocks, answerBlock(alert, parent, place)] : blocks
}

// Card

/** The rows of the card: two for an ask, one for a tell, and more for a larger view, up to four. */
function rowsOf(alert) {
  if (alert.view) return Math.min(4, 1 + Math.ceil(openspot.blocks(alert.view).length / 3))
  return isAsk(alert) ? 2 : 1
}

/** The longest question that leaves room for the detail under it, in characters: one line of `titleClass` on a
 * card four columns wide. */
const oneLine = 28

/** The classes of an alert's question or title on the card. */
const titleClass = "font-subheading font-semibold text-fit"

/** The head line of an alert on the card: its icon when it sends one and who sent it, or its title when it names
 * neither, then its time, in a pill for an ask, which takes the warning colour in its last minute. */
function headLine(alert, parent, title) {
  const id = `${alert.key}.head`
  const who = `${id}.who`
  const named = Boolean(alert.icon || alert.from || !title)
  const time = isAsk(alert)
    ? { class: "font-detail tabular-nums px-2 py-0.5 rounded-full bg-current/15 shrink-0", color: lastMinute(alert) ? "warn" : undefined }
    : { class: "font-detail text-secondary shrink-0" }
  return [
    { box: id, parent, class: `flex-row ${named ? "items-center" : "items-start"} justify-between gap-2` },
    named ? { box: who, parent: id, class: "grow flex-row items-center gap-1.5" } : { ...title, parent: id, class: `${title.class} grow` },
    alert.icon ? { picture: `${id}.icon`, parent: who, class: "size-4", value: alert.icon } : null,
    alert.from ? { text: `${id}.from`, parent: who, class: "font-detail text-secondary truncate", value: alert.from } : null,
    { text: `${id}.time`, parent: id, ...time, value: alert.time },
    named ? title : null,
  ].filter(Boolean)
}

/** The page of an alert on the card: its head line, then its question or title, with its detail under one of one line
 * when the page has room, or the sender's own view, then the buttons of an ask. The hint names the key that dismisses a tell. */
function cardFace(alert, rows, isOnly) {
  const id = alert.key
  const top = `${id}.top`
  const buttons = `${id}.buttons`
  const isAlone = !isAsk(alert) && rows === 1
  const title = alert.view ? null : { text: `${id}.title`, parent: top, class: `${titleClass} ${isAlone ? "truncate" : "line-clamp-2"}`, value: alert.title }
  return [
    { box: id, parent: "alerts", action: isOnly ? undefined : `route push ${id}`, class: `grow gap-inner ${isAlone ? "justify-center" : "justify-between"}` },
    { box: top, parent: id, class: isAlone ? "gap-0.5" : "gap-1" },
    ...headLine(alert, top, title),
    ...(alert.view ? [...ownView(alert, id, places.card), ...(isAsk(alert) ? [] : answerButtons(alert, id, places.card))] : [
      !isAlone && alert.detail && alert.title.length <= oneLine ? { text: `${id}.detail`, parent: top, class: "font-detail text-secondary truncate", value: alert.detail } : null,
      isAsk(alert) ? { box: buttons, parent: id, class: "flex-row gap-inner" } : null,
      ...answerButtons(alert, isAsk(alert) ? buttons : id, places.card),
    ]),
  ].filter(Boolean)
}

// Sheet

/** A section of the sheet's list: its head, then a group of rows. */
function section(id, title) {
  return [{ text: `${id}-head`, parent: "list", class: "font-section", value: title }, { box: id, parent: "list" }]
}

/** The time of an alert at the end of its row in the sheet, in the warning colour in its last minute. */
function timeBlock(alert, row) {
  return { number: `${row}.time`, parent: row, display: sheetTime(alert), color: lastMinute(alert) ? "warn" : undefined }
}

/** The row of an alert in the sheet, with its time at the end: Return opens its page, and its buttons show at the
 * sheet's foot while it is selected. */
function listRow(alert, group) {
  const id = idAt(places.row, alert)
  return [
    { item: id, parent: group, title: alert.title, detail: senderLine(alert), icon: alert.icon, "data.alert": alert.key, action: `route push ${alert.key}`, close: "false" },
    timeBlock(alert, id),
    isAsk(alert) ? { button: "press", parent: id, title: answerTitle } : null,
    ...answerButtons(alert, id, places.row),
  ].filter(Boolean)
}

/** The list of the alerts in the sheet: the asks, then the tells, each under its head when both wait. */
function alertList(alerts) {
  const groups = [["asks", "Ask you", alerts.filter(isAsk)], ["tells", "Tell you", alerts.filter((alert) => !isAsk(alert))]].filter(([, , some]) => some.length)
  const rows = groups.length > 1
    ? groups.flatMap(([id, title, some]) => [...section(id, title), ...some.flatMap((alert) => listRow(alert, id))])
    : alerts.flatMap((alert) => listRow(alert, "list"))
  return [{ box: "list", role: "list", recents: "false", class: "card:hidden" }, ...rows]
}

/** The field blocks of an alert's form, each under its label, with what you typed in it, and their options. */
function fieldBlocks(alert) {
  const id = alert.key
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

/** The head of a sheet that shows one alert: who sent it and its time, under the name of the spot. */
function sheetHead(alert) {
  return { frame: "", detail: [alert.from, sheetTime(alert)].filter(Boolean).join(" · "), class: "gap-inner" }
}

/** The page of one alert over the list. */
function alertSheet(alert) {
  return [sheetHead(alert), ...sheetBlocks(alert)]
}

/** The blocks of an alert's page: its question or title and its detail, or its sender's own view, then its fields and its buttons. */
function sheetBlocks(alert) {
  const id = idAt(places.page, alert)
  const inPage = (block) => ({ ...block, parent: block.parent ?? id })
  return [
    { box: id, class: "card:hidden gap-inner" },
    ...(alert.view ? ownView(alert, id, places.page) : [
      { text: `${id}.title`, parent: id, class: "font-title", value: alert.title },
      alert.detail ? { text: `${id}.detail`, parent: id, class: "text-secondary", value: alert.detail } : null,
    ]),
    ...(alert.form ? fieldBlocks(alert).map(inPage) : []),
    ...(alert.view && isAsk(alert) ? [] : [{ box: `${id}.foot`, parent: id, class: "gap-inner pt-2" }, ...answerButtons(alert, `${id}.foot`, places.page)]),
  ].filter(Boolean)
}

/** The alert last answered on its page, which the page keeps until the next one takes its place. */
let answered

/** Shows what comes after an alert that was answered in the sheet: the next one in its place, or the only one left. With
 * none left, the empty frame closes the sheet. */
async function showNext(alert, index, input, env) {
  const left = await waiting(env, Date.now())
  if (left.some((one) => keyOf(one) === keyOf(alert))) return
  if (!left.length || !input["openspot.route"]) return
  if (left.length === 1) return env.route.back({ root: true }).catch(() => {})
  return env.route.push(keyOf(left[Math.min(index, left.length - 1)]), { replace: true }).catch(() => {})
}

// Guide

/** The command that sends an alert from this Mac. */
const macCommand = 'openspot spot run alerts add title="Done"'

/** The action that opens Settings on the name of a new channel. */
const openChannels = "app settings --at add/alerts/channels"

/** Whether the sheet opened with no alert, so it shows how to start until one comes. */
let opensEmpty = false

/** The sheet with no alert, in the form of the empty page of Setups: a heading, what a program can do with an alert, a
 * button that opens the channels, and one that copies the command that sends an alert from this Mac. */
function guide() {
  const steps = [["ask", "checkmark.circle", "Approve a deploy with one press"], ["tell", "bell", "Hear when a long job is done"], ["anywhere", "cloud", "From this Mac, a server or a CI job"]]
  return [
    { frame: "", class: "gap-0" },
    { box: "head", class: "card:hidden gap-1.5 px-1.5 pt-2", children: [{ text: "title", class: "font-heading", value: "Let your programs ask you" }] },
    { box: "steps", class: "card:hidden gap-3 px-1.5 pt-4", children: steps.map(([id, icon, words]) => ({ box: id, class: "flex-row items-center gap-3", children: [
      { picture: `${id}-icon`, class: "size-4 shrink-0 text-accent", value: icon },
      { text: `${id}-words`, class: "grow", value: words },
    ] })) },
    { box: "end", class: "card:hidden gap-inner pt-4", children: [
      { button: "settings", class: "bg-accent", title: "Add a Channel…", shortcut: "cmd+return", action: openChannels, close: "false" },
      { button: "copy", title: "Copy a Command for This Mac", "data.command": macCommand },
    ] },
  ]
}

// Frame

/** The events of an open of the panel, at which Alerts reads the server. */
const openings = ["openspot.panel.open", "openspot.spot.want"]

/** The frame of the alerts: on the card a page for each in a stack, as tall as the tallest page, and on the sheet the
 * page of the only one, or the list of them. */
function alertsFrame(alerts) {
  const rows = Math.max(...alerts.map(rowsOf))
  const [only] = alerts
  const isOnly = alerts.length === 1
  return [
    { ...(isOnly ? sheetHead(only) : { frame: "", detail: `${alerts.length} waiting`, class: "gap-inner" }), rows: String(rows) },
    { box: "alerts", role: "stack", class: "grow gap-section sheet:hidden" },
    ...alerts.flatMap((alert) => cardFace(alert, rows, isOnly)),
    ...(isOnly ? sheetBlocks(only) : alertList(alerts)),
  ]
}

/** The frame of the card and the sheet, after a read of the server at each open of the panel and each minute it's open. The
 * page of one alert, whose route is its card id, shows only that alert. With none, the frame is empty, which closes the
 * sheet, unless the sheet opened with none. */
async function frame(input, env, reads) {
  if (reads || openings.includes(input["openspot.event"])) await readChannels(env)
  const now = Date.now()
  const drafts = await kept(env, draftsKey, {})
  const route = input["openspot.route"] || ""
  const alerts = (await waiting(env, now)).map((alert) => drawn(alert, drafts, now))
  const routed = route ? [...alerts, answered].find((alert) => alert?.key === route) : undefined
  if (routed && alerts.length) return alertSheet(routed)
  opensEmpty = !alerts.length && (opensEmpty || input["openspot.event"] === "openspot.sheet.open")
  if (alerts.length) return alertsFrame(alerts)
  return opensEmpty ? guide() : [{ frame: "" }]
}

export default {
  async show(input, env) {
    return frame(input, env)
  },
  async every(input, env) {
    return frame(input, env, await panelOpen(env))
  },
  async read(input, env) {
    await readChannels(env)
  },
  async add(input, env) {
    const { alert, lasts } = given(input)
    const now = Date.now()
    const alerts = await waiting(env, now)
    const id = input.id || newID()
    const old = byID(alerts, id)
    const asks = isAsk(alert)
    const sameKind = old && isAsk(old) === asks
    const due = lasts ? now + lasts * 1000 : sameKind ? old.due : now + (asks ? askTime : tellTime) * 1000
    const fresh = { ...alert, id, due, at: now }
    const others = alerts.filter((one) => one !== old)
    let room = others
    if (!old && room.length >= limit) {
      const oldest = asks ? room.find((one) => !isAsk(one)) : undefined
      if (!oldest) throw new Error(`${limit} alerts already wait. Try again when one has left.`)
      room = room.filter((one) => one !== oldest)
    }
    const answer = asks ? answerOf(id) : null
    if (sameKind) {
      await keep(env, alertsKey, alerts.map((one) => (one === old ? fresh : one)))
    } else if (old) {
      await keep(env, alertsKey, placed(others, fresh))
    } else {
      await keep(env, alertsKey, placed(room, fresh))
      await remember(fresh, asks ? "Waiting" : null, "bell.badge", env)
      await notify(fresh, env)
    }
    if (!asks) return { id }
    if (due !== old?.due) await env.timer.add(new Date(Math.ceil(due / 1000) * 1000).toISOString().replace(".000Z", "Z"), "expire", { id, due: String(due) })
    return answer
  },
  async remove(input, env) {
    const alert = byID(await waiting(env, Date.now()), input.id)
    if (!alert) throw new Error(`No alert waits with the id ${input.id}.`)
    await end(alert, { status: "closed", fields: {} }, "Closed", env)
  },
  async expire(input, env) {
    const alert = byID(await keptAlerts(env), input.id)
    if (alert && String(alert.due) === input.due) await end(alert, { status: "timeout", fields: {} }, "The time ran out", env)
  },
  async list(input, env) {
    return { id: (await waiting(env, Date.now())).filter((alert) => !alert.channel).map((alert) => alert.id) }
  },
  async choose(input, env) {
    const alert = await pressed(input, env)
    if (!alert) return
    const index = (await keptAlerts(env)).findIndex((one) => keyOf(one) === keyOf(alert))
    const next = () => input["openspot.item.data.sheet"] === "true" ? showNext(alert, index, input, env) : undefined
    answered = drawn(alert, await kept(env, draftsKey, {}), Date.now())
    const buttons = buttonsOf(alert)
    if (!buttons.length) {
      await end(alert, { status: "closed", fields: {} }, "Dismissed", env)
      return next()
    }
    const button = buttons.find((one) => one.id === input["openspot.item.data.button"])
    if (!button) return
    const fields = typed(alert, input, await kept(env, draftsKey, {}))
    if (button.role === "main" && lacksField({ ...alert, draft: fields })) return
    await end(alert, { button: button.id, status: "answered", fields }, `You chose ${button.title}`, env)
    await next()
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
  async channels(input, env) {
    return channelRows(env)
  },
  async delivery() {
    return [
      { frame: "" },
      { box: "list", role: "list" },
      { item: "mac", parent: "list", title: "This Mac", detail: "When you open the panel", icon: "laptopcomputer" },
    ]
  },
  async "channel-add"(input, env) {
    const name = (input.name || "").trim()
    if (!name) return nameForm()
    const answer = await callChannel("/channels", env, "POST", lines({ name }))
    const { id, token } = openspot.blocks(await answer.text())[0] ?? {}
    if (!id || !token) throw new Error(`The server gave no token for ${name}.`)
    try {
      await changeChannels(env, (all) => [...all, { id, name, notify: true }])
    } catch (error) {
      await callChannel(`/channels/${part(id)}`, env, "DELETE").catch(() => {})
      throw error
    }
    return tokenForm(name, `${answer.url.replace(/\/channels$/, "")}/${token}`)
  },
  async copy(input, env) {
    await env.clipboard.copy(undefined, { stdin: input.command ?? input["openspot.item.data.command"] })
    await env.notify("Copied.")
  },
  async "channel-remove"(input, env) {
    const id = input["openspot.item"]
    await callChannel(`/channels/${part(id)}`, env, "DELETE")
    await changeChannels(env, (all) => all.filter((channel) => channel.id !== id))
    await changeOutbox(env, (outbox) => Object.fromEntries(Object.entries(outbox).filter(([, { alert }]) => alert.channel !== id)))
    await readChannels(env)
  },
  async "channel-notify"(input, env) {
    const id = input["openspot.item.data.channel"]
    const notify = input["openspot.value"] === "true"
    await changeChannels(env, (all) => all.map((channel) => (channel.id === id ? { ...channel, notify } : channel)))
  },
}
