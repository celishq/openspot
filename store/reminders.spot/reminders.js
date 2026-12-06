/** The tiles of the sheet in reading order: id, title, icon, the words of the time language that it stands for, and
 * the words of a tile with no moment. Later and This Evening show only while their moment is today. */
const tiles = [
  ["later", "Later Today", "cup.and.saucer.fill", "later"],
  ["evening", "This Evening", "moon.stars.fill", "evening"],
  ["tomorrow", "Tomorrow", "sunrise.fill", "tomorrow"],
  ["weekend", "Weekend", "sofa.fill", "weekend"],
  ["week", "Next Week", "briefcase.fill", "next week"],
  ["someday", "Someday", "sparkles", null, "No date"],
  ["date", "Pick Date", "calendar.badge.clock", null, "Choose…"],
]

/** The tiles that name a moment only today. */
const today = ["later", "evening"]

/** The start of the link that opens a reminder in Reminders. */
const reminderLink = "x-apple-reminderkit://"

/** The list that keeps what Reminders brings back, from the settings, or Openspot. */
function listOf(settings) {
  return String(settings.list ?? "").trim() || "Openspot"
}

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

/** The number of days from the day of `now` to the day of `date`. */
function daysFrom(now, date) {
  return Math.round((at(date, 0, [0, 0]) - at(now, 0, [0, 0])) / 86400000)
}

/** The words under a tile: the time today, the weekday and time within a week, else the date. */
function words(date, now) {
  const time = `${date.getHours()}:${two(date.getMinutes())}`
  const days = daysFrom(now, date)
  if (days === 0) return time
  if (days < 7) return `${date.toLocaleDateString("en-US", { weekday: "short" })} ${time}`
  return date.toLocaleDateString("en-US", { month: "short", day: "numeric" })
}

/** The words of a day under its weekday: Today, Tomorrow, or its date. */
function dayWords(day, now) {
  const days = daysFrom(now, day)
  if (days === 0) return "Today"
  if (days === 1) return "Tomorrow"
  return day.toLocaleDateString("en-US", { month: "short", day: "numeric" })
}

/** The words of a moment, such as Fri, Dec 4, 9:00, or Someday. */
function when(moment) {
  if (!moment || moment === "someday") return "Someday"
  const date = new Date(moment)
  if (isNaN(date)) return moment
  return `${date.toLocaleDateString("en-US", { weekday: "short", month: "short", day: "numeric" })}, ${date.getHours()}:${two(date.getMinutes())}`
}

/** The tiles, three in a row: the one tile of a typed moment alone, else those whose title holds the typed text, with
 * no Someday when the reminder must keep a date. Pick Date opens the page of days. */
function tileBlocks(now, moments, text, list, hasSomeday = true) {
  const typed = text.trim()
  if (moments[typed]) {
    const moment = moments[typed]
    return [{ item: iso(moment), parent: list, title: dayWords(moment, now), detail: `${moment.getHours()}:${two(moment.getMinutes())}`, icon: "clock.fill", class: "bg-tile" }]
  }
  const query = typed.toLowerCase()
  const blocks = []
  for (const [id, title, icon, said, none] of tiles) {
    if (query && !title.toLowerCase().includes(query)) continue
    if (id === "someday" && !hasSomeday) continue
    const moment = said ? moments[said] : null
    if (said && !moment) continue
    if (today.includes(id) && daysFrom(now, moment) !== 0) continue
    const block = { item: id, parent: list, title, detail: moment ? words(moment, now) : none, icon, class: "bg-tile" }
    if (id === "date") block.route = "date"
    blocks.push(block)
  }
  return blocks
}

/** The icon of a link or a text: the favicon of a page, a link, or a quote. */
function iconOf(url) {
  const site = url ? /^(https:\/\/[^/]+)/.exec(url) : null
  if (site) return `${site[1]}/favicon.ico`
  return url ? "link" : "text.quote"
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

/** What the sheet keeps: a link, a text, or the link of a reminder, with its title and the app it came from, or nil. */
function subjectOf(input) {
  if (input.url !== undefined) {
    const url = [].concat(input.url)[0]
    if (url.startsWith(reminderLink)) return { kind: "reminder", link: url, title: input.title || "the reminder" }
    const app = frontApp()
    const tab = app ? readOf(["browser", "tab", app.app]) : null
    const isTab = tab?.url === url
    return { kind: "url", url, title: input.title || tab?.title || url, app: isTab ? app.app : "", name: isTab ? app.name : "" }
  }
  if (input.text !== undefined) {
    const text = [].concat(input.text).join("\n")
    return { kind: "text", text, title: text.split("\n")[0].trim() || text.trim() }
  }
  return null
}

/** The header of the sheet: what Return keeps and what happens to it. */
function header(subject) {
  if (subject.kind === "reminder") return { frame: "", title: `Change the date of “${subject.title}”`, detail: "Moves the reminder to the time you pick", icon: "calendar" }
  if (subject.kind === "url" && subject.app) return { frame: "", title: `Remind me of “${subject.title}”`, detail: `Closes the tab, and opens it again in ${subject.name} at the time you pick`, icon: iconOf(subject.url) }
  if (subject.kind === "url") return { frame: "", title: `Remind me of “${subject.title}”`, detail: "Opens the link again at the time you pick", icon: iconOf(subject.url) }
  return { frame: "", title: `Remind me of “${subject.title}”`, detail: "Reminders reminds you at the time you pick", icon: "text.quote" }
}

/** The sheet on a subject: its header and the tiles; a reminder keeps a date, so it has no Someday. */
function subjectSheet(subject, now, choices, text = "") {
  const moments = momentsOf([text.trim(), ...tileWords], now, choices)
  return [header(subject), { items: "list", class: "grid grid-cols-3" }, ...tileBlocks(now, moments, text, "list", subject.kind !== "reminder")]
}

/** Runs a command, and fails with what it said when it fails. */
function run(words, failure, input) {
  const ran = openspot.call(words, input)
  if (ran.code !== 0) throw new Error((ran.stderr || "").trim() || failure)
  return ran.stdout || ""
}

/** The open reminders of the list, or nil when Reminders has not been allowed yet. */
function waitingIn(settings) {
  const read = openspot.call(["reminders", "in", listOf(settings)])
  if ((read.stdout || "").trim() === "status=unasked") return null
  if (read.code !== 0) throw new Error((read.stderr || "").trim() || "Reminders could not read your reminders.")
  return openspot.blocks(read.stdout || "")
}

/** The row of a waiting reminder, which hands its link on with Tab. */
function waitingRow(reminder) {
  return { item: reminder.link, title: reminder.title, detail: reminder.due ? when(reminder.due) : "Someday", icon: iconOf(reminder.url), url: reminder.link, back: reminder.url || "", notes: reminder.notes || "" }
}

/** The Waiting page: each open reminder of the list, by its time and Someday last, which Return brings back now. */
function waitingPage(settings) {
  const reminders = waitingIn(settings)
  if (!reminders) return [{ item: "allow", title: "Allow Reminders", detail: "Keep links and notes in your reminders", icon: "checklist" }]
  const buttons = [{ button: "remove", title: "Remove", shortcut: "cmd+backspace" }, { button: "copy", title: "Copy" }]
  if (!reminders.length) return [{ item: "none", title: "Nothing waits", detail: "Press Tab on a link or a text, and choose Remind Me…" }]
  return [...buttons, ...reminders.map(waitingRow)]
}

/** The tiles alone, under the title of what another spot asks a time for. */
function pickSheet(now, choices, title, text = "") {
  const moments = momentsOf([text.trim(), ...tileWords], now, choices)
  return [title ? { frame: "", title } : { frame: "" }, { items: "tiles", class: "grid grid-cols-3" }, ...tileBlocks(now, moments, text, "tiles")]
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

/** The page that a route names, or nil for the first page. */
function page(route, now, choices) {
  if (route === "date") return days(now, choices)
  if (route.startsWith("date/")) return hours(route, now, choices)
  return null
}

/** The sheet: a page of Pick Date, the tiles for another spot, the tiles on a subject, or what waits. */
function sheet(input, env, text = "") {
  const now = new Date()
  const picked = choices(env.settings)
  const routed = page(input.route || "", now, picked)
  if (routed) return routed
  if (input.for) return pickSheet(now, picked, "", text)
  const subject = subjectOf(input)
  return subject ? subjectSheet(subject, now, picked, text) : waitingPage(env.settings)
}

/** The moment of a pressed tile or part of a day, or someday. */
function untilOf(item, now, choices) {
  if (item.includes("T") || item === "someday") return item
  const said = tiles.find(([id]) => id === item)?.[3]
  const moment = said ? momentsOf([said], now, choices)[said] : null
  if (!moment) throw new Error(`Reminders has no tile ${item}. Use later, evening, tomorrow, weekend or week.`)
  return iso(moment)
}

/** Keeps a timer that brings a link back at its time, in place of an older one for the same reminder. */
function arm(link, due, timers) {
  const older = timers.filter((timer) => timer["input.key"] === link)
  if (older.some((timer) => new Date(timer.at).getTime() === new Date(due).getTime())) return
  for (const timer of older) openspot.call(["timer", "remove", timer.item])
  run(["timer", "add", due, "back", `key=${link}`], "Reminders could not keep the time.")
}

/** The timers of the links that wait. */
function timers() {
  return openspot.blocks(openspot.call(["timer", "list"]).stdout || "").filter((block) => block.item && block["input.key"])
}

/** Makes a reminder of a link or a text in the list until the moment: a link has no alert and a timer brings it back,
 * and the front tab closes when it shows the link. */
async function keep(subject, until, env) {
  const time = ["--at", until === "someday" ? "none" : until, "--list", listOf(env.settings)]
  if (subject.kind === "url") {
    const made = openspot.blocks(run(["reminders", "add", "--url", subject.url, "--no-alert", ...time, subject.title], "Reminders could not keep the link."))[0]
    if (until !== "someday" && made?.link) arm(made.link, until, timers())
    if (subject.app) {
      const closed = openspot.blocks(openspot.call(["browser", "close", subject.app, "--url", subject.url]).stdout || "")[0]
      if (closed?.closed === "true") return env.toast(`Snoozed the tab until ${when(until)}.`)
    }
    return env.toast(`Snoozed the link until ${when(until)}.`)
  }
  const notes = subject.text.includes("\n") ? ["--notes", subject.text] : []
  run(["reminders", "add", ...notes, ...time, subject.title], "Reminders could not keep the text.")
  await env.toast(`Snoozed the text until ${when(until)}.`)
}

/** Moves a reminder to the moment. */
async function move(link, until, env) {
  run(["reminders", "move", link, until], "Reminders could not move the reminder.")
  await env.toast(`Moved it to ${when(until)}.`)
}

/** Brings a reminder back now: a link opens again and the reminder is done, and a text opens in Reminders. */
async function bringBack(reminder, env) {
  if (!reminder.url) return run(["reminders", "show", reminder.link], "Reminders could not open the reminder.")
  openspot.call(["browser", "open", reminder.url])
  run(["reminders", "done", reminder.link], "Reminders could not tick the reminder.")
  await env.toast(`Opened ${reminder.title} again.`)
}

/** Keeps a link or a text for an hour from now, or moves a reminder there. */
async function inAnHour(input, env) {
  const subject = subjectOf(input)
  if (!subject) return
  const until = iso(new Date(Date.now() + 3600000))
  if (subject.kind === "reminder") return move(subject.link, until, env)
  await keep(subject, until, env)
}

/** The words around `/remind`, with the command taken out. */
function remindWords(text) {
  return String(text || "").replace(/(^|\s)\/remind(\s|$)/, " ").replace(/\s+/g, " ").trim()
}

/** The row that previews the reminder that typed words make, which Return adds, or none when they make none. */
function remindRow(text) {
  const words = remindWords(text)
  if (!words) return []
  const made = openspot.call(["reminders", "add", "--dry-run", words])
  if (made.code !== 0) return []
  if ((made.stdout || "").trim() === "status=unasked") return [{ item: "allow", title: "Allow Reminders", detail: "Add reminders from the search", icon: "checklist" }]
  const row = openspot.blocks(made.stdout || "")[0]
  return row ? [{ item: "add-reminder", title: row.title, detail: row.detail, icon: "plus.circle", words }] : []
}

/** Adds the reminder that the words make, and says so. */
async function addReminder(words, env) {
  if (!words) throw new Error("Type what to remind you of before /remind, such as call mom tomorrow at 10.")
  const added = openspot.blocks(run(["reminders", "add", words], "Reminders could not add the reminder."))[0]
  await env.toast(`Added ${added?.title || words}.`)
}

/** The waiting reminder of a link, read again from the list, or nil when it is done, gone or in another list. */
function waiting(link, settings) {
  return (waitingIn(settings) || []).find((reminder) => reminder.link === link) ?? null
}

/** Shows what waits, or the tiles on a link, a text or a reminder; another spot's pick shows only the tiles. A press
 * of a tile keeps or moves, and a press of what waits brings it back now. Remind Me… opens the tiles on a chip, Remind
 * Me in an Hour keeps it or moves a reminder at once, Change Date… opens the tiles on a reminder, and Mark as Done ticks
 * it. back opens a link when its timer ends, and a change of the reminders sets the timers again. `/remind` with words
 * previews the reminder they make, and Return adds it. */
export default {
  async show(input, env) {
    return sheet(input, env)
  },
  async "sheet.text"(input, env) {
    return sheet(input, env, input.value || "")
  },
  async search({ text }) {
    return remindRow(text)
  },
  async command({ text }, env) {
    await addReminder(remindWords(text), env)
  },
  async pick({ title }, env) {
    return pickSheet(new Date(), choices(env.settings), title)
  },
  async at({ tile }, env) {
    return { until: untilOf(tile, new Date(), choices(env.settings)) }
  },
  async press(input, env) {
    const item = input.item
    if (!item || item === "none" || item === "date" || item.startsWith("date/")) return
    if (item === "allow") return run(["reminders", "in", listOf(env.settings)], "Reminders could not read your reminders.")
    if (item === "add-reminder") return addReminder(input["item.words"], env)
    const now = new Date()
    if (input.for) return { until: untilOf(item, now, choices(env.settings)) }
    if (item.startsWith(reminderLink)) return bringBack({ link: item, url: input["item.back"], title: input["item.title"] || "it" }, env)
    const subject = subjectOf(input)
    if (!subject) return
    const until = untilOf(item, now, choices(env.settings))
    if (subject.kind === "reminder") return move(subject.link, until, env)
    await keep(subject, until, env)
  },
  async hour(input, env) {
    await inAnHour(input, env)
  },
  async "hour-text"(input, env) {
    await inAnHour(input, env)
  },
  async done({ url, title }, env) {
    run(["reminders", "done", url], "Reminders could not tick the reminder.")
    await env.toast(title ? `Marked “${title}” as done.` : "Marked it as done.")
  },
  async remove({ item }, env) {
    if (!item?.startsWith(reminderLink)) return
    run(["reminders", "remove", item], "Reminders could not remove the reminder.")
    await env.toast("Removed it.")
  },
  async copy(input, env) {
    const value = input["item.back"] || input["item.notes"] || input["item.title"]
    if (!value) return
    run(["clipboard", "copy"], "Reminders could not copy it.", value)
    await env.toast("Copied.")
  },
  async back({ key }, env) {
    const reminder = key ? waiting(key, env.settings) : null
    if (!reminder?.url || !reminder.due) return
    if (new Date(reminder.due) > new Date(Date.now() + 60000)) return arm(reminder.link, reminder.due, timers())
    await bringBack(reminder, env)
  },
  async "reminders.change"(_, env) {
    const reminders = waitingIn(env.settings)
    if (!reminders) return
    const kept = timers()
    const due = reminders.filter((reminder) => reminder.url && reminder.due)
    for (const reminder of due) arm(reminder.link, reminder.due, kept)
    for (const timer of kept) {
      if (!due.some((reminder) => reminder.link === timer["input.key"])) openspot.call(["timer", "remove", timer.item])
    }
  },
}
