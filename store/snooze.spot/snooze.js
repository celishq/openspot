/** The tiles of the snooze sheet in reading order: id, title, icon, the words of the time language that it stands
 * for, and the words of a tile with no moment. */
const tiles = [
  ["hour", "In an Hour", "clock.fill", "in an hour"],
  ["later", "Later", "cup.and.saucer.fill", "later"],
  ["evening", "Evening", "moon.stars.fill", "evening"],
  ["tomorrow", "Tomorrow", "sunrise.fill", "tomorrow"],
  ["weekend", "Weekend", "sofa.fill", "weekend"],
  ["week", "Next Week", "briefcase.fill", "next week"],
  ["month", "In a Month", "calendar", "in a month"],
  ["someday", "Someday", "sparkles", null, "No date"],
  ["date", "Pick Date", "calendar.badge.clock", null, "Choose…"],
]

/** The kinds of a value, as a chip, a row, a timer and a timeline entry write them. */
const kinds = ["url", "text", "file"]

/** The hour and minute of a setting such as `8:30`, or the fallback. */
function clock(text, fallback) {
  const match = /^(\d{1,2}):(\d{2})$/.exec((text || "").trim())
  return match ? [Number(match[1]), Number(match[2])] : fallback
}

/** The choices of the person, from the settings of the call. */
function choices(settings) {
  const value = (key) => String(settings[key] ?? "").trim()
  return {
    morning: clock(value("morning"), [8, 0]),
    evening: clock(value("evening"), [19, 0]),
    later: parseInt(value("later"), 10) > 0 ? parseInt(value("later"), 10) : 3,
    weekend: value("weekend").toLowerCase() === "sunday" ? 0 : 6,
  }
}

/** Two digits. */
function two(number) {
  return String(number).padStart(2, "0")
}

/** The day `days` after `from`, at the hour and minute. */
function at(from, days, [hour, minute]) {
  return new Date(from.getFullYear(), from.getMonth(), from.getDate() + days, hour, minute)
}

/** A moment as ISO 8601 in the Mac's own zone, such as `2026-11-20T08:00:00+01:00`. */
function iso(date) {
  const offset = -date.getTimezoneOffset()
  const sign = offset >= 0 ? "+" : "-"
  const zone = `${sign}${two(Math.floor(Math.abs(offset) / 60))}:${two(Math.abs(offset) % 60)}`
  return `${date.getFullYear()}-${two(date.getMonth() + 1)}-${two(date.getDate())}T${two(date.getHours())}:${two(date.getMinutes())}:00${zone}`
}

/** The words that `openspot date read` takes for the choices of the person. */
function flags(choices) {
  const time = ([hour, minute]) => `${hour}:${two(minute)}`
  return ["--morning", time(choices.morning), "--evening", time(choices.evening), "--later", String(choices.later), "--weekend", choices.weekend === 0 ? "sunday" : "saturday"]
}

/** The moment of each phrase that names one still to come, by phrase, as `openspot date read` reads them all in one
 * call, at the morning for a day with no time. */
function momentsOf(phrases, now, choices) {
  const asked = [...new Set(phrases.filter((phrase) => phrase.trim()))]
  if (!asked.length) return {}
  const read = openspot.call(["date", "read", ...flags(choices)], asked.join("\n"))
  const moments = {}
  for (const block of openspot.blocks(read.stdout || "")) {
    const moment = block.at ? new Date(block.at) : null
    if (moment && moment > now) moments[block.words] = moment
  }
  return moments
}

/** The words of each tile that names a moment. */
const tileWords = tiles.map(([, , , said]) => said).filter(Boolean)

/** The words under a tile: the time today, the weekday and time within a week, else the date. */
function words(date, now) {
  const time = `${date.getHours()}:${two(date.getMinutes())}`
  const days = Math.round((at(date, 0, [0, 0]) - at(now, 0, [0, 0])) / 86400000)
  if (days === 0) return time
  if (days < 7) return `${date.toLocaleDateString("en-US", { weekday: "short" })} ${time}`
  return date.toLocaleDateString("en-US", { month: "short", day: "numeric" })
}

/** The words of a day under its weekday: Today, Tomorrow, or its date. */
function dayWords(day, now) {
  const days = Math.round((at(day, 0, [0, 0]) - at(now, 0, [0, 0])) / 86400000)
  if (days === 0) return "Today"
  if (days === 1) return "Tomorrow"
  return day.toLocaleDateString("en-US", { month: "short", day: "numeric" })
}

/** The words of a moment, such as Fri, Dec 4, 9:00, or Someday. */
function when(moment) {
  if (moment === "someday") return "Someday"
  const date = new Date(moment)
  if (isNaN(date)) return moment
  return `${date.toLocaleDateString("en-US", { weekday: "short", month: "short", day: "numeric" })}, ${date.getHours()}:${two(date.getMinutes())}`
}

/** The phrases of typed text that may name its moment: the whole text, and with nothing to snooze each end of it. */
function typedPhrases(text, hasSubject) {
  const typed = text.trim()
  if (!typed || hasSubject) return [typed]
  const parts = typed.split(/\s+/)
  return [typed, ...parts.slice(1).map((_, at) => parts.slice(at + 1).join(" "))]
}

/** What typed text names: a moment, and a note to remember when Snooze has nothing else, such as `call mom 2h`, whose
 * time is the longest end of its words that names a moment. */
function typedParts(text, moments, hasSubject) {
  const typed = text.trim()
  if (!typed) return {}
  if (moments[typed]) return { moment: moments[typed] }
  if (hasSubject) return {}
  const parts = typed.split(/\s+/)
  for (let start = 1; start < parts.length; start++) {
    const moment = moments[parts.slice(start).join(" ")]
    if (moment) return { moment, note: parts.slice(0, start).join(" ") }
  }
  return { note: typed }
}

/** The tiles, three in a row, each with the note it snoozes: the one tile of a typed moment alone, else those whose
 * title holds the typed text. Pick Date opens the page of days. */
function tileBlocks(now, moments, text, parts, list = "list", isEmpty = false) {
  const blocks = []
  const tile = (block) => blocks.push({ ...block, parent: list, ...(parts.note ? { note: parts.note } : isEmpty ? { close: "false" } : {}) })
  if (parts.moment) {
    tile({ item: iso(parts.moment), title: dayWords(parts.moment, now), detail: `${parts.moment.getHours()}:${two(parts.moment.getMinutes())}`, icon: "clock.fill", class: "bg-tile" })
    return blocks
  }
  const query = parts.note ? "" : text.trim().toLowerCase()
  for (const [id, title, icon, said, none] of tiles) {
    if (query && !title.toLowerCase().includes(query)) continue
    const moment = said ? moments[said] : null
    if (said && !moment) continue
    const block = { item: id, title, detail: moment ? words(moment, now) : none, icon, class: "bg-tile" }
    if (id === "date") block.route = "date"
    tile(block)
  }
  return blocks
}

/** The icon of what is snoozed: the favicon of a link, the file itself, or the app it is from. */
function iconOf(subject) {
  const site = subject.kind === "url" ? /^(https:\/\/[^/]+)/.exec(subject.values[0]) : null
  if (site) return `${site[1]}/favicon.ico`
  if (subject.kind === "url") return "link"
  if (subject.kind === "file" && subject.values.length === 1) return subject.values[0]
  return subject.path || (subject.kind === "text" ? "text.quote" : "doc.on.doc")
}

/** What the header calls what Snooze snoozes, such as “A page” or 2 files. */
function named(subject) {
  if (subject.kind === "file" && subject.values.length > 1) return `${subject.values.length} files`
  return `“${subject.title}”`
}

/** What a snooze does to what it snoozes, and how it comes back. */
function effect(subject) {
  if (subject.kind === "url" && subject.isTab) return `Closes the tab, and opens it again in ${subject.name} at the time you pick`
  if (subject.kind === "url") return "Opens the link again at the time you pick"
  const from = subject.name ? `From ${subject.name}. ` : ""
  return `${from}A toast brings ${subject.kind === "file" && subject.values.length > 1 ? "them" : "it"} back at the time you pick`
}

/** The header of the sheet: what Return snoozes and what the snooze does, a note typed when nothing can be snoozed,
 * or a line that asks for one. */
function header(subject, note) {
  if (subject.kind) return { frame: "", title: `Snooze ${named(subject)}`, detail: effect(subject), icon: iconOf(subject) }
  if (note) return { frame: "", title: `Snooze “${note}”`, detail: "A toast reminds you at the time you pick", icon: "bell.fill" }
  const nothing = subject.name ? `Nothing to snooze in ${subject.name}.` : "Nothing to snooze."
  return { frame: "", title: "Snooze a reminder", detail: `${nothing} Type what and when, such as call mom 2h` }
}

/** The app in front of Openspot, as its id, its name and its path, or nil. */
function frontApp() {
  const app = openspot.blocks(openspot.call(["front", "app"]).stdout || "")[0]
  return app?.app ? app : null
}

/** The answer of a read, as its first block, or nil when it failed or read nothing. */
function readOf(words) {
  const read = openspot.call(words)
  return read.code === 0 ? openspot.blocks(read.stdout || "")[0] ?? null : null
}

/** What is in front: the front tab of a browser, the files selected in Finder, or the selected text, with its app. */
function front() {
  const app = frontApp()
  if (!app) return {}
  const from = { app: app.app, name: app.name, path: app.path }
  const tab = readOf(["browser", "tab", app.app])
  if (tab?.url) return { ...from, kind: "url", values: [tab.url], title: tab.title || tab.url, isTab: true }
  const picked = readOf(["selection", "read", app.app])
  if (picked?.file) {
    const files = [].concat(picked.file)
    return { ...from, kind: "file", values: files, title: files.map(base).join(", ") }
  }
  if (picked?.text) return { ...from, kind: "text", values: [picked.text], title: picked.text.split("\n")[0] }
  return from
}

/** What Snooze snoozes: the value it opened on, with the app it came from, else what is in front. */
function subjectOf(input) {
  const kind = kinds.find((kind) => input[kind] !== undefined)
  if (!kind) return front()
  const values = [].concat(input[kind])
  const app = frontApp()
  const from = app && (!input.app || input.app === app.app) ? { app: app.app, name: app.name, path: app.path } : { app: input.app || "" }
  return { ...from, kind, values, title: kind === "file" ? values.map(base).join(", ") : kind === "text" ? values[0].split("\n")[0] : input.title || values[0] }
}

/** The last part of a path. */
function base(path) {
  return path.split("/").filter(Boolean).pop() || path
}

/** The file in the spot's data folder that keeps each snoozed item. */
const book = "snoozed.json"

/** Each item that the data folder keeps: its key, its time or someday, its kind and values, its title, its browser and
 * its app. */
function kept() {
  const read = openspot.call(["file", "read", book])
  if (read.code !== 0 || !(read.stdout || "").trim()) return []
  return JSON.parse(read.stdout)
}

/** Keeps the items as the whole of the data folder's book. */
function keep(items) {
  run(["file", "write", book], "Snooze could not keep what it snoozed.", JSON.stringify(items, null, 2) + "\n")
}

/** Each snoozed item with its timer: those of the data folder, then those of an older Snooze, whose timer holds the item. */
function snoozed() {
  const timers = openspot.blocks(openspot.call(["timer", "list"]).stdout || "").filter((block) => block.item)
  const byKey = new Map(timers.map((block) => [block["input.key"], block]))
  const items = kept().map((item) => ({ ...item, id: item.key, timer: byKey.get(item.key)?.item || "", at: byKey.get(item.key)?.at || item.at }))
  const older = timers.filter((block) => kinds.some((kind) => block[`input.${kind}`] !== undefined)).map((block) => {
    const kind = kinds.find((kind) => block[`input.${kind}`] !== undefined)
    return {
      id: block.item, timer: block.item, at: block.at, kind, values: [].concat(block[`input.${kind}`]),
      title: block["input.title"] || "", browser: block["input.browser"] || "", app: block["input.app"] || "", key: block["input.key"] || "",
    }
  })
  return [...items, ...older]
}

/** Takes an item out of Snooze: its timer ends, and the data folder forgets it. */
function forget(item) {
  if (item.timer) openspot.call(["timer", "remove", item.timer])
  const items = kept()
  if (items.some((each) => each.key === item.key)) keep(items.filter((each) => each.key !== item.key))
}

/** The row of a snoozed item, which hands its value on with Tab. */
function waitingRow(item) {
  const row = { item: item.id, title: item.title || item.values[0], detail: item.at === "someday" ? "Someday" : `Until ${when(item.at)}`, icon: iconOf(item) }
  row[item.kind] = item.values
  return row
}

/** The Waiting page: each snoozed item with the time it comes back, which Return brings back now. */
function waitingPage() {
  const rows = snoozed().map(waitingRow)
  const buttons = [{ button: "remove", title: "Remove", shortcut: "cmd+backspace" }, { button: "copy", title: "Copy" }, { button: "wake", title: "Bring All Back", scope: "spot" }]
  return rows.length ? [...buttons, ...rows] : [{ item: "none", title: "Nothing waits", detail: "What you snooze waits here until its time" }]
}

/** The sheet: what Return snoozes, the tiles and what waits; for another spot, only the tiles under its title. */
function sheet(now, choices, input, text = "") {
  if (input.for) return pickSheet(now, choices, "", text)
  const subject = subjectOf(input)
  const moments = momentsOf([...typedPhrases(text, Boolean(subject.kind)), ...tileWords], now, choices)
  const parts = typedParts(text, moments, Boolean(subject.kind))
  return [
    header(subject, parts.note),
    { items: "list", class: "grid grid-cols-3" },
    { button: "help", title: "How Snooze Works", scope: "spot" },
    { button: "waiting", parent: "list", title: "Show Waiting", scope: "spot" },
    ...tileBlocks(now, moments, text, parts, "list", !subject.kind),
  ]
}

/** The tiles alone, under the title of what another spot asks a time for. */
function pickSheet(now, choices, title, text = "") {
  const moments = momentsOf([text.trim(), ...tileWords], now, choices)
  const parts = typedParts(text, moments, true)
  return [title ? { frame: "", title } : { frame: "" }, { items: "tiles", class: "grid grid-cols-3" }, ...tileBlocks(now, moments, text, parts, "tiles")]
}

/** The parts of the day that a picked day offers: title, icon, and its hour and minute, from the person's choices for
 * the morning and the evening. */
function dayParts(choices) {
  return [
    ["Morning", "sunrise.fill", choices.morning],
    ["Noon", "sun.max.fill", [12, 0]],
    ["Afternoon", "cup.and.saucer.fill", [15, 0]],
    ["Evening", "moon.stars.fill", choices.evening],
    ["Night", "moon.zzz.fill", [21, 0]],
  ]
}

/** The Pick Date page: the next twelve days as tiles, each with its weekday and its date. A day is offered while one
 * of its parts is still to come. */
function days(now, choices) {
  const blocks = [{ frame: "" }, { items: "days", class: "grid grid-cols-3" }]
  const last = dayParts(choices).map(([, , hour]) => hour).reduce((a, b) => (a[0] * 60 + a[1] > b[0] * 60 + b[1] ? a : b))
  for (let offset = at(now, 0, last) > now ? 0 : 1, count = 0; count < 12; offset++, count++) {
    const day = at(now, offset, [0, 0])
    const route = `date/${day.getFullYear()}-${two(day.getMonth() + 1)}-${two(day.getDate())}`
    const weekday = day.toLocaleDateString("en-US", { weekday: "long" })
    blocks.push({ item: route, parent: "days", title: weekday, detail: dayWords(day, now), icon: "calendar", class: "bg-tile", route, "route.title": `${weekday}, ${day.toLocaleDateString("en-US", { month: "long", day: "numeric" })}` })
  }
  return blocks
}

/** The page of one day: its parts still to come, each with the time it stands for. */
function hours(route, now, choices) {
  const [year, month, date] = route.slice("date/".length).split("-").map(Number)
  const blocks = [{ frame: "" }, { items: "hours", class: "grid grid-cols-3" }]
  for (const [title, icon, [hour, minute]] of dayParts(choices)) {
    const moment = new Date(year, month - 1, date, hour, minute)
    if (moment <= now) continue
    blocks.push({ item: iso(moment), parent: "hours", title, detail: `${hour}:${two(minute)}`, icon, class: "bg-tile" })
  }
  return blocks
}

/** How Snooze Works: one line, then a fact with an icon on each row, which a press leaves alone. */
function helpPage() {
  const facts = [
    ["moon.zzz", "Pick a time. A tab closes, and files and text wait."],
    ["bell.fill", "At that time, a link opens again in its browser, and a toast says what came back."],
    ["tray.full", "Show Waiting lists what waits. Return brings an item back now."],
    ["keyboard", "Type a time, such as 2h, fri 9am or next christmas."],
    ["text.cursor", "With nothing in front, type what and when, such as call mom 2h."],
    ["power", "It waits through a restart, and comes back when the Mac wakes."],
  ]
  return [
    { frame: "", class: "gap-part" },
    { text: "line", title: "Put something away now. It comes back at the time you pick." },
    { items: "facts" },
    ...facts.map(([icon, title], index) => ({ item: `fact-${index + 1}`, parent: "facts", title, icon, hides: "press" })),
  ]
}

/** The page that a route names, or nil for the first page. */
function page(route, now, choices) {
  if (route === "help") return helpPage()
  if (route === "waiting") return waitingPage()
  if (route === "date") return days(now, choices)
  if (route.startsWith("date/")) return hours(route, now, choices)
  return null
}

/** The moment of a pressed tile or part of a day, or someday. */
function untilOf(item, now, choices) {
  if (item.includes("T") || item === "someday") return item
  const said = tiles.find(([id]) => id === item)?.[3]
  const moment = said ? momentsOf([said], now, choices)[said] : null
  if (!moment) throw new Error(`Snooze has no tile ${item}. Use hour, later, evening, tomorrow, weekend, week or month.`)
  return iso(moment)
}

/** Runs a command, and fails with what it said when it fails. */
function run(words, failure, input) {
  const ran = openspot.call(words, input)
  if (ran.code !== 0) throw new Error((ran.stderr || "").trim() || failure)
  return ran.stdout || ""
}

/** The lines of a value, such as `url=…`, or one `file=` for each file. */
function valueWords(item) {
  return item.values.map((value) => `${item.kind}=${value}`)
}

/** Writes the status of an item in Snooze's timeline, under the key that its later statuses replace. */
function status(item, detail) {
  const words = ["timeline", "add", ...valueWords(item), `title=${item.title}`, `detail=${detail}`, `key=${item.key}`]
  if (item.app) words.push(`app=${item.app}`)
  openspot.call(words)
}

/** Snoozes what Snooze shows until the moment: the data folder keeps it, a timer brings it back, its timeline entry
 * says it waits, and the front tab closes when it shows the link. */
async function snooze(subject, until, env) {
  const isTab = subject.kind === "url" && Boolean(subject.app) && readOf(["browser", "tab", subject.app]) !== null
  const item = {
    key: `snooze-${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 8)}`, at: until, kind: subject.kind, values: subject.values,
    title: subject.title, browser: isTab ? subject.app : "", app: subject.app || "",
  }
  const timer = run(["timer", "add", until, "back", `key=${item.key}`], "Snooze could not keep the time.").trim()
  try {
    keep([...kept(), item])
  } catch (error) {
    openspot.call(["timer", "remove", timer])
    throw error
  }
  status(item, until === "someday" ? "Waiting · someday" : `Waiting until ${when(until)}`)
  if (isTab) {
    const closed = openspot.blocks(openspot.call(["browser", "close", item.app, "--url", item.values[0]]).stdout || "")[0]
    if (closed?.closed === "true") return env.toast("Snoozed the tab.")
  }
  if (item.kind === "url") return env.toast("Snoozed the link.")
  if (item.kind === "text") return env.toast("Snoozed the text.")
  await env.toast(item.values.length === 1 ? "Snoozed the file." : `Snoozed ${item.values.length} files.`)
}

/** Brings an item back: its timeline entry says it is back, and a link opens again in its browser. */
async function bringBack(item, env) {
  status(item, `Back since ${when(new Date().toISOString())}`)
  const name = item.title || item.values[0]
  if (item.kind === "url") {
    openspot.call(["browser", "open", item.values[0], ...(item.browser ? ["--app", item.browser] : [])])
    return env.toast(`Opened ${name} again.`)
  }
  await env.toast(`${name} is back. Press \`⌘Y\` on Snooze to find it.`)
}

/** The snoozed item of a timer id, or nil. */
function waiting(id) {
  return snoozed().find((item) => item.id === id) ?? null
}

/** Shows what Snooze snoozes, its tiles and what waits, or a page of Pick Date; typed text names a moment, or a note
 * to remember when there is nothing to snooze; pick shows the tiles under the title of what another spot snoozes, and
 * a press there gives the moment as `until`; at gives the moment of a tile with no sheet. A press of a tile snoozes,
 * and a press of what waits brings it back now. Snooze… opens the sheet on a chip, and Snooze for an hour snoozes it
 * at once; back brings an item back when its timer ends. */
export default {
  async show(input, env) {
    const now = new Date()
    return page(input.route || "", now, choices(env.settings)) ?? sheet(now, choices(env.settings), input)
  },
  async "sheet.text"(input, env) {
    const now = new Date()
    return page(input.route || "", now, choices(env.settings)) ?? sheet(now, choices(env.settings), input, input.value || "")
  },
  async pick({ title }, env) {
    return pickSheet(new Date(), choices(env.settings), title)
  },
  async at({ tile }, env) {
    return { until: untilOf(tile, new Date(), choices(env.settings)) }
  },
  async press(input, env) {
    const item = input.item
    if (!item || item === "none" || item === "date" || item.startsWith("date/") || item.startsWith("fact-")) return
    const now = new Date()
    if (input.for) return { until: untilOf(item, now, choices(env.settings)) }
    const held = waiting(item)
    if (held) {
      forget(held)
      return bringBack(held, env)
    }
    const subject = subjectOf(input)
    const note = input["item.note"]
    const what = subject.kind ? subject : note ? { kind: "text", values: [note], title: note, app: subject.app, name: subject.name } : null
    if (!what) return env.toast("Nothing to snooze. Type what to remember, or open Snooze over a tab, files or a text.")
    await snooze(what, untilOf(item, now, choices(env.settings)), env)
  },
  async waiting() {
    run(["route", "push", "waiting", "--title", "Waiting"], "Snooze could not show what waits.")
  },
  async help() {
    run(["route", "push", "help", "--title", "How Snooze Works"], "Snooze could not show how it works.")
  },
  async hour(input, env) {
    await snooze(subjectOf(input), untilOf("hour", new Date(), choices(env.settings)), env)
  },
  async remove({ item }) {
    const held = item ? waiting(item) : null
    if (!held) return
    forget(held)
    status(held, "Removed")
  },
  async copy({ item }, env) {
    const held = item ? waiting(item) : null
    if (!held) return
    const copied = held.kind === "file" ? openspot.call(["clipboard", "copy", ...held.values]) : openspot.call(["clipboard", "copy"], held.values[0])
    if (copied.code !== 0) throw new Error((copied.stderr || "").trim() || "Snooze could not copy it.")
    await env.toast("Copied.")
  },
  async wake(_, env) {
    for (const item of snoozed()) {
      forget(item)
      await bringBack(item, env)
    }
  },
  async back(input, env) {
    const kind = kinds.find((kind) => input[kind] !== undefined)
    if (kind) return bringBack({ kind, values: [].concat(input[kind]), title: input.title || "", browser: input.browser || "", app: input.app || "", key: input.key || "" }, env)
    const item = kept().find((each) => each.key === input.key)
    if (!item) return
    forget(item)
    await bringBack(item, env)
  },
}
