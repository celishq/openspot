/** The tiles of the sheet in reading order: id, title, icon, the words of the time language that it stands for, and
 * the words of a tile with no moment. Later and This Evening show only while their moment is today. */
const tiles = [
  ["later", "Later Today", "cup.and.saucer.fill", "later"],
  ["evening", "This Evening", "moon.stars.fill", "evening"],
  ["tomorrow", "Tomorrow", "sunrise.fill", "tomorrow"],
  ["weekend", "Weekend", "sofa.fill", "weekend"],
  ["week", "Next Week", "briefcase.fill", "next week"],
  ["someday", "Someday", "sparkles", null, "No date"],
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
 * no Someday when the reminder must keep a date. */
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
    blocks.push({ item: id, parent: list, title, detail: moment ? words(moment, now) : none, icon, class: "bg-tile" })
  }
  return blocks
}

/** The icon of a link or a text: the icon of a page's site, a link, or a quote; with a wait of 0 only an icon Openspot
 * kept. */
function iconOf(url, wait) {
  if (!url) return "text.quote"
  const read = openspot.call(["link", "read", url, ...(wait === undefined ? [] : ["--wait", String(wait)])])
  const link = read.code === 0 ? openspot.blocks(read.stdout || "")[0] : null
  return link?.icon || "link"
}

/** What the sheet keeps: a link, a text, or the link of a reminder, with its title and the app it came from, or nil. */
function subjectOf(input) {
  const title = input["openspot.title"]
  const link = input["value.url"] ?? input.url
  if (link !== undefined) {
    const url = [].concat(link)[0]
    if (url.startsWith(reminderLink)) return { kind: "reminder", link: url, title: title || "the reminder" }
    return { kind: "url", url, title: title || url, app: input["openspot.app"] || "" }
  }
  if (input["value.text"] !== undefined) {
    const text = [].concat(input["value.text"]).join("\n")
    return { kind: "text", text, title: text.split("\n")[0].trim() || text.trim() }
  }
  return null
}

/** The header of the sheet: what Return keeps and what happens to it. */
function header(subject) {
  if (subject.kind === "reminder") return { frame: "", title: `Change the date of “${subject.title}”`, detail: "Moves the reminder to the time you pick", icon: "calendar" }
  if (subject.kind === "url" && subject.app) return { frame: "", title: `Remind me of “${subject.title}”`, detail: "Closes the tab, and opens it again at the time you pick", icon: iconOf(subject.url) }
  if (subject.kind === "url") return { frame: "", title: `Remind me of “${subject.title}”`, detail: "Opens the link again at the time you pick", icon: iconOf(subject.url) }
  return { frame: "", title: `Remind me of “${subject.title}”`, detail: "Reminders reminds you at the time you pick", icon: "text.quote" }
}

/** The sheet on a subject: its header and the tiles; a reminder keeps a date, so it has no Someday. */
function subjectSheet(subject, now, choices, text = "") {
  const moments = momentsOf([text.trim(), ...tileWords], now, choices)
  return [header(subject), { box: "list", role: "list", class: "grid grid-cols-3" }, ...tileBlocks(now, moments, text, "list", subject.kind !== "reminder")]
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

/** The row of a waiting reminder, which holds only its link. */
function waitingRow(reminder) {
  return { item: reminder.url, title: reminder.title, detail: reminder.due ? when(reminder.due) : "Someday", icon: iconOf(reminder.page, 0), url: reminder.url, "data.title": reminder.title }
}

/** The page of an empty list, as the basics page of Openspot shows its facts: a heading and its line, a fact with a
 * symbol on each line, and one button that opens Reminders. */
function emptyPage() {
  const facts = [
    ["tab", "arrow.right.to.line", "Press Tab on a link or text", "Then choose Remind Me…"],
    ["type", "keyboard", "Or type a reminder", "Here, or use /remind anywhere"],
    ["back", "bell", "It comes back on time", "On your Mac and iPhone"],
  ]
  return [
    { frame: "", class: "gap-0" },
    { box: "head", class: "gap-1.5 px-1.5 pt-2" },
    { text: "title", parent: "head", class: "font-heading", value: "Nothing waiting yet" },
    { text: "line", parent: "head", class: "font-subheading text-secondary", value: "Save it now. Get it back later." },
    { box: "facts", class: "gap-4 px-1.5 pt-4" },
    ...facts.flatMap(([id, icon, title, detail]) => [
      { box: id, parent: "facts", class: "flex-row items-center gap-3" },
      { picture: `${id}-icon`, parent: id, class: "size-4 shrink-0 text-accent", value: icon },
      { box: `${id}-words`, parent: id, class: "grow" },
      { text: `${id}-title`, parent: `${id}-words`, value: title },
      { text: `${id}-detail`, parent: `${id}-words`, class: "font-detail text-secondary", value: detail },
    ]),
    { box: "foot", class: "gap-2 px-1.5 pt-6" },
    { button: "open-list", parent: "foot", title: "Open Reminders", close: "false" },
  ]
}

/** The Waiting page: the reminder that typed words make, then each open reminder of the list, by its time and Someday
 * last, which Return brings back now. */
function waitingPage(settings, text = "") {
  const reminders = waitingIn(settings)
  if (!reminders) return [{ item: "allow", title: "Allow Reminders", detail: "Keep links and notes in your reminders", icon: "checklist" }]
  const typed = remindRow(text, listOf(settings))
  if (!reminders.length && !typed.length) return emptyPage()
  return [{ button: "remove-row", title: "Remove", shortcut: "cmd+backspace" }, ...typed, ...reminders.map(waitingRow)]
}

/** The tiles alone, under the title of what another spot asks a time for. */
function pickSheet(now, choices, title, text = "") {
  const moments = momentsOf([text.trim(), ...tileWords], now, choices)
  return [title ? { frame: "", title } : { frame: "" }, { box: "tiles", role: "list", class: "grid grid-cols-3" }, ...tileBlocks(now, moments, text, "tiles")]
}

/** The sheet: the tiles for another spot, the tiles on a subject, or what waits. */
function sheet(input, env, text = "") {
  const now = new Date()
  const picked = choices(env.settings)
  if (input["openspot.for"]) return pickSheet(now, picked, "", text)
  const subject = subjectOf(input)
  return subject ? subjectSheet(subject, now, picked, text) : waitingPage(env.settings, text)
}

/** The moment of a pressed tile or a typed time, or someday. */
function untilOf(item, now, choices) {
  if (item.includes("T") || item === "someday") return item
  const said = tiles.find(([id]) => id === item)?.[3]
  const moment = said ? momentsOf([said], now, choices)[said] : null
  if (!moment) throw new Error(`Reminders has no tile ${item}. Use later, evening, tomorrow, weekend or week.`)
  return iso(moment)
}

/** The timers of the spot. */
function timers() {
  return openspot.blocks(openspot.call(["timer", "list"]).stdout || "").filter((block) => block.item)
}

/** Opens each waiting link whose time came and ticks it, and keeps one timer for the next link to come. */
async function sync(env) {
  const reminders = waitingIn(env.settings)
  if (!reminders) return
  const soon = Date.now() + 60000
  const links = reminders.filter((reminder) => reminder.page && reminder.due)
  for (const reminder of links.filter((reminder) => new Date(reminder.due) <= soon)) await bringBack(reminder, env)
  const next = links.map((reminder) => reminder.due).filter((due) => new Date(due) > soon).sort((a, b) => new Date(a) - new Date(b))[0]
  const kept = timers()
  const isNext = (timer) => next && new Date(timer.at).getTime() === new Date(next).getTime()
  for (const timer of kept.filter((timer) => !isNext(timer))) openspot.call(["timer", "remove", timer.item])
  if (next && !kept.some(isNext)) run(["timer", "add", next, "back"], "Reminders could not keep the time.")
}

/** Makes a reminder of a link or a text in the list until the moment: a link has no alert and a timer brings it back,
 * and the tab it came from closes when its front tab still shows the link. */
async function keep(subject, until, env) {
  const time = ["--at", until === "someday" ? "none" : until, "--list", listOf(env.settings)]
  if (subject.kind === "url") {
    run(["reminders", "add", "--url", subject.url, "--no-alert", ...time, subject.title], "Reminders could not keep the link.")
    await sync(env)
    if (subject.app) {
      const closed = openspot.blocks(openspot.call(["browser", "close", subject.app, "--url", subject.url]).stdout || "")[0]
      if (closed?.closed === "true") return env.notify(`Snoozed the tab until ${when(until)}.`)
    }
    return env.notify(`Snoozed the link until ${when(until)}.`)
  }
  const notes = subject.text.includes("\n") ? ["--notes", subject.text] : []
  run(["reminders", "add", ...notes, ...time, subject.title], "Reminders could not keep the text.")
  await env.notify(`Snoozed the text until ${when(until)}.`)
}

/** Moves a reminder to the moment, with no alert when it is a link that Reminders brings back. */
async function move(link, until, env) {
  const kept = waiting(link, env.settings)
  run(["reminders", "move", link, ...(kept?.page ? ["--no-alert"] : []), until], "Reminders could not move the reminder.")
  if (kept?.page) await sync(env)
  await env.notify(`Moved it to ${when(until)}.`)
}

/** Brings a reminder back now: a link opens again and the reminder is done, and a text opens in Reminders. */
async function bringBack(reminder, env) {
  if (!reminder.page) return run(["reminders", "show", reminder.url], "Reminders could not open the reminder.")
  openspot.call(["browser", "open", reminder.page])
  run(["reminders", "done", reminder.url], "Reminders could not tick the reminder.")
  await env.notify(`Opened ${reminder.title} again.`)
}

/** Keeps a link or a text for an hour from now, or moves a reminder there. */
async function inAnHour(input, env) {
  const subject = subjectOf(input)
  if (!subject) return
  const until = iso(new Date(Date.now() + 3600000))
  if (subject.kind === "reminder") return move(subject.link, until, env)
  await keep(subject, until, env)
}

/** Deletes a reminder, and says so. */
async function remove(link, title, env) {
  run(["reminders", "remove", link], "Reminders could not remove the reminder.")
  await env.notify(title ? `Removed “${title}”.` : "Removed it.")
}

/** The words around `/remind`, with the command taken out. */
function remindWords(text) {
  return String(text || "").replace(/(^|\s)\/remind(\s|$)/, " ").replace(/\s+/g, " ").trim()
}

/** The row that previews the reminder that typed words make in the list, or the default list, which Return adds, or none
 * when they make none. */
function remindRow(text, list) {
  const words = remindWords(text)
  if (!words) return []
  const made = openspot.call(["reminders", "add", "--dry-run", ...(list ? ["--list", list] : []), words])
  if (made.code !== 0) return []
  if ((made.stdout || "").trim() === "status=unasked") return [{ item: "allow", title: "Allow Reminders", detail: "Add reminders from the search", icon: "checklist" }]
  const row = openspot.blocks(made.stdout || "")[0]
  return row ? [{ item: "add-reminder", title: row.title, detail: row.detail, icon: "plus.circle", "data.words": words, ...(list ? { "data.list": list } : {}) }] : []
}

/** Adds the reminder that the words make, in the list or the default list, and says so. */
async function addReminder(words, env, list) {
  if (!words) throw new Error("Type what to remind you of before /remind, such as call mom tomorrow at 10.")
  const added = openspot.blocks(run(["reminders", "add", ...(list ? ["--list", list] : []), words], "Reminders could not add the reminder."))[0]
  await env.notify(`Added ${added?.title || words}.`)
}

/** The waiting reminder of a link, read again from the list, or nil when it is done, gone or in another list. */
function waiting(link, settings) {
  return (waitingIn(settings) || []).find((reminder) => reminder.url === link) ?? null
}

/** Shows what waits, or the tiles on a link, a text or a reminder; another spot's pick shows only the tiles. A press
 * of a tile keeps or moves, and a press of what waits brings it back now. Remind Me… opens the tiles on a chip or a
 * reminder, Remind Me in an Hour keeps it or moves a reminder at once, and Mark as Done and Remove act on a reminder.
 * back and a change of the reminders open the links whose time came and set the next timer. `/remind` with words
 * previews the reminder they make, and Return adds it. */
export default {
  async show(input, env) {
    return sheet(input, env)
  },
  async "openspot.sheet.text"(input, env) {
    return sheet(input, env, input["openspot.value"] || "")
  },
  async search(input) {
    const query = input["openspot.query"] || ""
    return /(^|\s)\/remind(\s|$)/.test(query) ? remindRow(query) : []
  },
  async command(input, env) {
    await addReminder(remindWords(input["openspot.text"]), env)
  },
  async pick({ title }, env) {
    return pickSheet(new Date(), choices(env.settings), title)
  },
  async at({ tile }, env) {
    return { until: untilOf(tile, new Date(), choices(env.settings)) }
  },
  async press(input, env) {
    const item = input["openspot.item"]
    if (!item || item === "none") return
    if (item === "allow") return run(["reminders", "in", listOf(env.settings)], "Reminders could not read your reminders.")
    if (item === "add-reminder") return addReminder(input["openspot.item.data.words"], env, input["openspot.item.data.list"])
    const now = new Date()
    if (input["openspot.for"]) return { until: untilOf(item, now, choices(env.settings)) }
    if (item.startsWith(reminderLink)) return bringBack(waiting(item, env.settings) ?? { url: item, title: input["openspot.item.data.title"] || "it" }, env)
    const subject = subjectOf(input)
    if (!subject) return
    const until = untilOf(item, now, choices(env.settings))
    if (subject.kind === "reminder") return move(subject.link, until, env)
    await keep(subject, until, env)
  },
  async hour(input, env) {
    await inAnHour(input, env)
  },
  async done({ url, "openspot.title": title }, env) {
    run(["reminders", "done", url], "Reminders could not tick the reminder.")
    await env.notify(title ? `Marked “${title}” as done.` : "Marked it as done.")
  },
  async "open-list"() {
    run(["reminders", "show"], "Reminders could not open.")
  },
  async remove({ url, "openspot.title": title }, env) {
    await remove(url, title, env)
  },
  async "remove-row"(input, env) {
    const item = input["openspot.item"]
    if (item?.startsWith(reminderLink)) await remove(item, input["openspot.item.data.title"], env)
  },
  async back(_, env) {
    await sync(env)
  },
  async "openspot.reminders.change"(_, env) {
    await sync(env)
  },
}
