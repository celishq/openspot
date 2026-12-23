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
 * the sheet, and the Timeline keeps each alert and how it ended. A text that comes to a channel the person picked is an alert too: its
 * lines are the inputs of an add, and any other text is its title and its detail. Its answer goes back to its sender, who
 * may change it or take it back until then. An answer that can't go out yet goes again later, and one that comes too late
 * says why. */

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

/** The most senders that one alert of a channel answers. */
const senderLimit = 20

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

/** The last change of the alerts or of the outbox, which the next one waits for, so that none is lost. */
let lastChange = Promise.resolve()

/** Runs a change after the ones before it. */
function inTurn(change) {
  const next = lastChange.then(change)
  lastChange = next.catch(() => {})
  return next
}

/** The alerts that wait, without each ask from this Mac whose call has ended. */
async function keptAlerts(env) {
  return (await kept(env, alertsKey, [])).filter((alert) => (alert.channel ? alert.messages : !isAsk(alert) || callers.has(alert.id)))
}

/** Keeps the alerts as `change` gives them, and gives back what they were. */
function changeAlerts(env, change) {
  return inTurn(async () => {
    const alerts = await keptAlerts(env)
    await keep(env, alertsKey, change(alerts))
    return alerts
  })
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

/** Whether the sender of an alert from a channel may still read its answer. */
function isAwaited(alert) {
  return Boolean(alert.messages) && (isAsk(alert) || alert.waits)
}

/** The key of an alert, which is its card's id: the address of its channel, or `local` for one from this Mac, and its own id. */
function keyOf(alert) {
  return `${alert.channel ?? "local"}.${alert.id}`
}

/** The alert with the id, which a program on this Mac sent. */
function byID(alerts, id) {
  return alerts.find((alert) => !alert.channel && alert.id === id)
}

/** The alert that `add` or a channel was given, or why it can't show. */
function given(input) {
  if (!input.title?.trim()) throw new Error("An alert needs a title.")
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

/** Whether two alerts are one: from one place, with one id or one message. */
function isSame(one, other) {
  return one.channel === other.channel && (one.id === other.id || Boolean(one.messages?.some(({ id }) => sends(other, id))))
}

/** Whether an alert is of the message with the id. */
function sends(alert, id) {
  return Boolean(alert.messages?.some((message) => message.id === id))
}

/** Whether two alerts ask or tell the same, so that one answer fits both. */
function saysSame(one, other) {
  return ["title", "detail", "approve", "reject", "form", "view"].every((key) => one[key] === other[key])
}

/** The messages of an alert that takes the place of `old`: its own, after those that say the same. */
function messagesOf(alert, old) {
  const others = old.messages.filter(({ id }) => !sends(alert, id))
  return saysSame(old, alert) ? [...others, ...alert.messages].slice(-senderLimit) : alert.messages
}

/** Puts an alert on the card, in place of the same one that waits, and gives it as it waits now. Its time is `lasts` seconds from
 * `from`, or else what the same one has left, or the usual time. */
async function put(alert, lasts, from, env) {
  const asks = isAsk(alert)
  let fresh
  let old
  await changeAlerts(env, (alerts) => {
    old = alerts.find((one) => isSame(one, alert))
    const sameKind = old && isAsk(old) === asks
    const due = lasts ? from + lasts * 1000 : sameKind ? old.due : from + (asks ? askTime : tellTime) * 1000
    fresh = { ...alert, id: old?.id ?? alert.id, due, version: newID() }
    if (old?.messages) fresh.messages = messagesOf(alert, old)
    if (sameKind) return alerts.map((one) => (one === old ? fresh : one))
    let room = alerts.filter((one) => one !== old)
    if (!old && room.length >= limit) {
      const oldest = asks || alert.channel ? room.find((one) => !isAsk(one)) : undefined
      if (!oldest) throw new Error(`${limit} alerts already wait. Try again when one has left.`)
      room = room.filter((one) => one !== oldest)
    }
    return placed(room, fresh)
  })
  const replaced = old?.messages?.filter(({ id }) => !sends(fresh, id)) ?? []
  if (replaced.length && isAwaited(old)) await answerSenders({ ...old, messages: replaced }, { status: "closed" }, env)
  if (!old) {
    await remember(fresh, asks ? "Waiting" : null, "bell.badge", env)
    await notify(fresh, env)
  }
  if ((asks || isAwaited(fresh)) && fresh.due !== old?.due) await env.timer.add(timeAt(fresh.due), "expire", { alert: keyOf(fresh), due: String(fresh.due) })
  return fresh
}

/** A time in milliseconds as a timer takes it, never before it. */
function timeAt(ms) {
  return new Date(Math.ceil(ms / 1000) * 1000).toISOString().replace(".000Z", "Z")
}

/** Ends each alert whose time ran out, and gives the ones that wait. The timer of one whose sender waits ends it, since a read
 * sends no answer. */
async function waiting(env, now) {
  for (const alert of await keptAlerts(env)) if (alert.due <= now && !isAwaited(alert)) await end(alert, { status: "timeout", fields: {} }, "The time ran out", env)
  return (await keptAlerts(env)).filter((alert) => alert.due > now)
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

/** Shows a notification of an alert that arrived while the card is off the panel, and of one from a channel also while the
 * panel is closed, unless the person turned that off. */
async function notify(alert, env) {
  const always = alert.channel && env.settings.notify && !(await panelOpen(env))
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

/** Tells the spots that bind Alerts how an alert from this Mac ended. One from a channel stays out, since anyone with the address
 * chooses its id. */
async function announce(alert, answer, env) {
  if (alert.channel) return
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

/** The alert that a card's button names, or none when its words changed since the button was drawn. */
async function pressed(input, env) {
  const [key, version] = [input["openspot.item.data.alert"], input["openspot.item.data.version"]]
  return (await waiting(env, Date.now())).find((alert) => keyOf(alert) === key && alert.version === version)
}

/** Ends an alert that still waits: it leaves the card, its answer goes to its waiting calls or to its senders, the spots that
 * bind Alerts hear it, and the Timeline says how it ended. An answer that comes too late counts for nothing. */
async function end(alert, answer, words, env) {
  const isIt = (one) => keyOf(one) === keyOf(alert) && one.version === alert.version
  const goesAgain = isAwaited(alert) && answer.status !== "timeout"
  const isEnded = await inTurn(async () => {
    const alerts = await keptAlerts(env)
    if (!alerts.some(isIt)) return false
    if (goesAgain) await post(alert, answer, env)
    await keep(env, alertsKey, alerts.filter((one) => !isIt(one)))
    return true
  })
  if (!isEnded) return
  await dropDraft(alert, env)
  if (!alert.channel) settle(alert.id, answer)
  if (goesAgain && !(await sendAll(alert, env))) return
  if (isAwaited(alert) && !goesAgain) await answerSenders(alert, answer, env)
  await announce(alert, answer, env)
  await remember(alert, words, "bell", env)
}

// Channels

/** What a text of a channel can name, one per line. */
const inputs = ["title", "detail", "icon", "approve", "reject", "form", "view", "id", "timeout"]

/** The most characters that a plain text gives the title and the detail. */
const titleLength = 200
const detailLength = 2000

/** The inputs of an alert in a text: its lines of `key=value`, its JSON object, or its first line as the title and the rest as the
 * detail. */
function inputsOf(text) {
  const words = text.trim()
  if (words.startsWith("{")) {
    let values
    try {
      values = JSON.parse(words)
    } catch {
      throw new Error("The text starts as JSON, and it isn't.")
    }
    return Object.fromEntries(Object.entries(values).filter(([, value]) => value !== null).map(([key, value]) => [key, wordsOf(value)]))
  }
  if (inputs.some((key) => words.startsWith(`${key}=`))) {
    const [block] = openspot.blocks(words.replace(/\n\s*\n/g, "\n"))
    return Object.fromEntries(Object.entries(block).map(([key, value]) => [key, wordsOf(value)]))
  }
  const [title, ...rest] = words.split("\n")
  return { title: title.trim().slice(0, titleLength), detail: rest.join("\n").trim().slice(0, detailLength) }
}

/** A value of JSON or of a block as text, with a line for each part of a list. */
function wordsOf(value) {
  if (Array.isArray(value)) return value.map(wordsOf).join("\n")
  return typeof value === "object" ? JSON.stringify(value) : String(value)
}

/** The alert that a text of a channel asks for, with the seconds it lasts, or why it can't show. */
function read(text) {
  const values = inputsOf(text)
  const unknown = Object.keys(values).find((key) => !inputs.includes(key))
  if (unknown) throw new Error(`An alert takes no ${unknown}.`)
  return { ...given(values), id: values.id }
}

/** Shows the text that came to a channel as an alert. One that can't show answers its sender why, and says so on the card. */
async function hear(input, env) {
  const now = Date.now()
  const [message, version] = [input["openspot.message"], input["openspot.version"]]
  const sent = Date.parse(input["openspot.sent"]) || now
  const wait = Date.parse(input["openspot.wait"])
  const source = { channel: input["openspot.address"], from: input["openspot.channel"], messages: [{ id: message, version }], waits: Boolean(wait), at: sent }
  const late = await dropAnswer(message, env)
  if (late) await refuse(late, "It changed before your answer arrived.", env)
  let found
  try {
    found = read(input["openspot.value"] || "")
  } catch (error) {
    if (wait) await env.channel.answer(message, { version, text: lines({ error: error.message }) }).catch(() => {})
    found = { alert: { title: "An alert can't show", detail: error.message } }
    source.waits = false
  }
  const lasts = found.lasts ?? (wait ? Math.max(1, Math.round((wait - sent) / 1000)) : null)
  const alert = { ...found.alert, ...source, id: found.id || message }
  if (sent + (lasts ?? (isAsk(alert) ? askTime : tellTime)) * 1000 > now) {
    try {
      return await put(alert, lasts, sent, env)
    } catch (error) {
      return env.channel.answer(message, { version, text: lines({ error: error.message }) }).catch(() => {})
    }
  }
  if (isAwaited(alert)) await answerSenders(alert, { status: "timeout" }, env)
}

/** Takes away the alert of a message that its sender took back, unless another sender still asks it. */
async function forget(input, env) {
  const message = input["openspot.message"]
  await dropAnswer(message, env)
  let gone
  await changeAlerts(env, (alerts) => alerts.flatMap((alert) => {
    if (!sends(alert, message)) return [alert]
    const messages = alert.messages.filter(({ id }) => id !== message)
    if (messages.length) return [{ ...alert, messages }]
    gone = alert
    return []
  }))
  if (!gone) return
  await dropDraft(gone, env)
  await remember(gone, "Removed", "bell", env)
}

// Outbox

/** The cache key of the outbox: each answer that has not reached its sender yet, by the id of the message it answers. */
const outboxKey = "outbox"

/** The exit code of an answer that could not reach the server, and the shortest and the longest pause before it goes again, in seconds. */
const unreachedCode = 5
const firstPause = 60
const longestPause = 900

/** Lines of `key=value`, each new line in a value written as `\n`. */
function lines(values) {
  return Object.entries(values).map(([key, value]) => `${key}=${String(value).replace(/\\/g, "\\\\").replace(/\n/g, "\\n")}\n`).join("")
}

/** Keeps the outbox as `change` gives it. */
function changeOutbox(env, change) {
  return inTurn(async () => keep(env, outboxKey, change(await kept(env, outboxKey, {}))))
}

/** Drops the answer to a message from the outbox, and gives it when there was one. */
async function dropAnswer(message, env) {
  const answer = (await kept(env, outboxKey, {}))[message]
  if (answer) await changeOutbox(env, ({ [message]: _, ...others }) => others)
  return answer
}

/** The lines that answer the senders of an alert. */
function answerLines(answer) {
  return lines(answer.button ? { button: answer.button, ...answer.fields } : { status: answer.status })
}

/** Puts the answer to each message of an alert in the outbox, with a timer that sends it when Openspot quits before it went out. An
 * answer whose time ran out leaves. */
async function post(alert, answer, env) {
  const entry = { text: answerLines(answer), title: alert.title, from: alert.from, isPress: Boolean(answer.button), due: alert.due, pause: firstPause }
  const now = Date.now()
  const others = Object.entries(await kept(env, outboxKey, {})).filter(([, { due }]) => due > now)
  await keep(env, outboxKey, Object.fromEntries([...others, ...alert.messages.map(({ id, version }) => [id, { ...entry, version }])]))
  for (const { id } of alert.messages) await env.timer.add(timeAt(now + firstPause * 1000), "send", { message: id })
}

/** Sends the answer in the outbox to each message of an alert, and tells whether the newest one can still get it. */
async function sendAll(alert, env) {
  const newest = alert.messages.at(-1)
  const sent = await Promise.all(alert.messages.map((message) => send(message.id, env, message === newest)))
  return sent.at(-1)
}

/** Tells each sender of an alert how it ended without an answer. */
async function answerSenders(alert, answer, env) {
  await Promise.all(alert.messages.map(({ id, version }) => env.channel.answer(id, { version, text: answerLines(answer) }).catch(() => {})))
}

/** Sends the answer to a message in the outbox, which leaves it once its sender has it or can't get it. An answer that can't
 * reach the server stays for its timer. */
async function send(message, env, says = true) {
  const answer = (await kept(env, outboxKey, {}))[message]
  if (!answer) return true
  try {
    await env.channel.answer(message, { version: answer.version, text: answer.text })
  } catch (error) {
    if (error.cause === unreachedCode && Date.now() < answer.due) return true
    const isOpen = await dropAnswer(message, env)
    if (isOpen && says && answer.isPress) await refuse(answer, error.message.trim(), env)
    return !answer.isPress
  }
  await dropAnswer(message, env)
  return true
}

/** Sends the answer to a message again, after a timer for the next time, since Openspot may quit before this one goes out. */
async function sendAgain(message, env) {
  const answer = (await kept(env, outboxKey, {}))[message]
  if (!answer) return
  const pause = Math.min(longestPause, answer.pause * 2)
  await changeOutbox(env, (outbox) => (outbox[message] ? { ...outbox, [message]: { ...answer, pause } } : outbox))
  await env.timer.add(timeAt(Date.now() + pause * 1000), "send", { message })
  await send(message, env)
}

/** Says why an answer wasn't sent. */
async function refuse(answer, why, env) {
  await env.notify(`Your answer to ${answer.from} wasn't sent.`, { detail: why }).catch(() => {})
  await remember(answer, "Your answer wasn't sent", "bell", env)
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
  return { action: "choose", close: "false", "data.alert": alert.key, "data.version": alert.version, "data.button": button.id, "data.sheet": place.inSheet ? "true" : undefined }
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

/** The action that opens the Settings of Alerts, where the person picks its channels. */
const openChannels = "app settings --at spot/alerts"

/** Whether the sheet opened with no alert, so it shows how to start until one comes. */
let opensEmpty = false

/** The sheet with no alert, a guide: a heading, what a program can do with an alert, a
 * button that opens the channels, and one that copies the command that sends an alert from this Mac. */
function guide() {
  return [{ frame: "" }, { box: "guide", role: "guide", class: "card:hidden", title: "Let your programs ask you", children: [
    { item: "ask", icon: "checkmark.circle", title: "Approve a deploy with one press" },
    { item: "tell", icon: "bell", title: "Hear when a long job is done" },
    { item: "anywhere", icon: "cloud", title: "From this Mac, a server or a CI job" },
    { button: "settings", class: "bg-accent", title: "Add a Channel…", shortcut: "cmd+return", action: openChannels, close: "false" },
    { button: "copy", title: "Copy a Command for This Mac", "data.command": macCommand },
  ] }]
}

// Frame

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

/** The frame of the card and the sheet. The
 * page of one alert, whose route is its card id, shows only that alert. With none, the frame is empty, which closes the
 * sheet, unless the sheet opened with none. */
async function frame(input, env) {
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
    return frame(input, env)
  },
  async "openspot.channel.message"(input, env) {
    await hear(input, env)
  },
  async "openspot.channel.remove"(input, env) {
    await forget(input, env)
  },
  async send(input, env) {
    await sendAgain(input.message, env)
  },
  async add(input, env) {
    const { alert, lasts } = given(input)
    const id = input.id || newID()
    const now = Date.now()
    await waiting(env, now)
    const answer = isAsk(alert) ? answerOf(id) : null
    try {
      await put({ ...alert, id, at: now }, lasts, now, env)
    } catch (error) {
      callers.delete(id)
      throw error
    }
    return answer ?? { id }
  },
  async remove(input, env) {
    const alert = byID(await waiting(env, Date.now()), input.id)
    if (!alert) throw new Error(`No alert waits with the id ${input.id}.`)
    await end(alert, { status: "closed", fields: {} }, "Closed", env)
  },
  async expire(input, env) {
    const alert = (await keptAlerts(env)).find((one) => keyOf(one) === input.alert)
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
  async copy(input, env) {
    await env.clipboard.copy(undefined, { stdin: input["openspot.item.data.command"] })
    await env.notify("Copied.")
  },
}
