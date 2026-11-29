/** The tiles of the snooze sheet in reading order: id, title, icon, and the words of a tile with no moment. */
const tiles = [
  ["hour", "In an Hour", "clock.fill"],
  ["later", "Later", "cup.and.saucer.fill"],
  ["evening", "Evening", "moon.stars.fill"],
  ["tomorrow", "Tomorrow", "sunrise.fill"],
  ["weekend", "Weekend", "sofa.fill"],
  ["week", "Next Week", "briefcase.fill"],
  ["month", "In a Month", "calendar"],
  ["someday", "Someday", "sparkles", "No date"],
  ["date", "Pick Date", "calendar.badge.clock", "Choose…"],
]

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

/** The day `days` after `from`, at the hour and minute. */
function at(from, days, [hour, minute]) {
  return new Date(from.getFullYear(), from.getMonth(), from.getDate() + days, hour, minute)
}

/** The moment each tile stands for at `now`, by its id, or nil for one with no moment. */
function times(now, choices) {
  const minutes = now.getHours() * 60 + now.getMinutes()
  const morning = choices.morning[0] * 60 + choices.morning[1]
  const evening = choices.evening[0] * 60 + choices.evening[1]
  const later = new Date(now.getTime() + choices.later * 3600 * 1000)
  const weekday = now.getDay()
  const isWeekend = weekday === 6 || weekday === 0
  const toWeekend = isWeekend ? (choices.weekend - weekday + 7) % 7 || 7 : (choices.weekend - weekday + 7) % 7
  const month = new Date(now.getFullYear(), now.getMonth() + 1, 1, ...choices.morning)
  const lastDay = new Date(month.getFullYear(), month.getMonth() + 1, 0).getDate()
  month.setDate(Math.min(now.getDate(), lastDay))
  return {
    hour: new Date(now.getTime() + 3600 * 1000),
    later: minutes < morning ? at(now, 0, choices.morning) : minutes >= evening ? at(now, 1, choices.morning) : later,
    evening: minutes >= evening ? at(now, 1, choices.evening) : at(now, 0, choices.evening),
    tomorrow: at(now, 1, choices.morning),
    weekend: at(now, toWeekend === 0 ? 7 : toWeekend, choices.morning),
    week: at(now, (8 - weekday) % 7 || 7, choices.morning),
    month,
  }
}

/** Two digits. */
function two(number) {
  return String(number).padStart(2, "0")
}

/** A moment as ISO 8601 in the Mac's own zone, such as `2026-11-20T08:00:00+01:00`. */
function iso(date) {
  const offset = -date.getTimezoneOffset()
  const sign = offset >= 0 ? "+" : "-"
  const zone = `${sign}${two(Math.floor(Math.abs(offset) / 60))}:${two(Math.abs(offset) % 60)}`
  return `${date.getFullYear()}-${two(date.getMonth() + 1)}-${two(date.getDate())}T${two(date.getHours())}:${two(date.getMinutes())}:00${zone}`
}

/** The words under a tile: the time today, the weekday and time within a week, else the date. */
function words(date, now) {
  const time = `${date.getHours()}:${two(date.getMinutes())}`
  const days = Math.round((at(date, 0, [0, 0]) - at(now, 0, [0, 0])) / 86400000)
  if (days === 0) return time
  if (days < 7) return `${date.toLocaleDateString("en-US", { weekday: "short" })} ${time}`
  return date.toLocaleDateString("en-US", { month: "short", day: "numeric" })
}

/** The moment that typed words name, as `openspot date read` reads them, at the morning of the person for a day with
 * no time, or nil when they name no moment still to come. */
function typed(text, now, choices) {
  const words = text.trim()
  if (!words) return null
  const found = /^item=(\d{4})-(\d{2})-(\d{2})(?: (\d{2}):(\d{2}))?$/m.exec(openspot.call(["date", "read", words]).stdout || "")
  if (!found) return null
  const [year, month, day] = [Number(found[1]), Number(found[2]) - 1, Number(found[3])]
  const moment = found[4] === undefined ? new Date(year, month, day, ...choices.morning) : new Date(year, month, day, Number(found[4]), Number(found[5]))
  return moment > now ? moment : null
}

/** The sheet: a grid of tiles, three in a row, each with its icon, its title and the time it stands for, under a title
 * when one is given. Pick Date opens the page of days under the route base. Typed text keeps the tiles whose title
 * holds it, after a first tile of the moment it names. */
function sheet(now, choices, title, text = "", base = "") {
  const moments = times(now, choices)
  const blocks = [title ? { frame: "", title } : { frame: "" }, { items: "tiles", class: "grid grid-cols-3" }]
  const query = text.trim().toLowerCase()
  const moment = typed(text, now, choices)
  const shown = new Set(Object.values(moments).map(iso))
  if (moment && !shown.has(iso(moment))) {
    blocks.push({ item: iso(moment), parent: "tiles", title: dayWords(moment, now), detail: `${moment.getHours()}:${two(moment.getMinutes())}`, icon: "clock.fill", class: "bg-tile" })
  }
  for (const [id, title, icon, none] of tiles) {
    if (query && !title.toLowerCase().includes(query)) continue
    const moment = moments[id]
    const tile = { item: id, parent: "tiles", title, detail: moment ? words(moment, now) : none, icon, class: "bg-tile" }
    if (id === "date") tile.route = `${base}date`
    blocks.push(tile)
  }
  return blocks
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

/** The words of a day under its weekday: Today, Tomorrow, or its date. */
function dayWords(day, now) {
  const days = Math.round((at(day, 0, [0, 0]) - at(now, 0, [0, 0])) / 86400000)
  if (days === 0) return "Today"
  if (days === 1) return "Tomorrow"
  return day.toLocaleDateString("en-US", { month: "short", day: "numeric" })
}

/** The Pick Date page: the next twelve days as tiles, each with its weekday and its date, under the route base. A day is
 * offered while one of its parts is still to come. */
function days(now, choices, base = "") {
  const blocks = [{ frame: "" }, { items: "days", class: "grid grid-cols-3" }]
  const last = dayParts(choices).map(([, , hour]) => hour).reduce((a, b) => (a[0] * 60 + a[1] > b[0] * 60 + b[1] ? a : b))
  for (let offset = at(now, 0, last) > now ? 0 : 1, count = 0; count < 12; offset++, count++) {
    const day = at(now, offset, [0, 0])
    const route = `${base}date/${day.getFullYear()}-${two(day.getMonth() + 1)}-${two(day.getDate())}`
    const weekday = day.toLocaleDateString("en-US", { weekday: "long" })
    blocks.push({ item: route, parent: "days", title: weekday, detail: dayWords(day, now), icon: "calendar", class: "bg-tile", route, "route.title": `${weekday}, ${day.toLocaleDateString("en-US", { month: "long", day: "numeric" })}` })
  }
  return blocks
}

/** The page of one day: its parts still to come, each with the time it stands for. */
function hours(route, now, choices) {
  const [year, month, date] = route.slice(route.lastIndexOf("date/") + "date/".length).split("-").map(Number)
  const blocks = [{ frame: "" }, { items: "hours", class: "grid grid-cols-3" }]
  for (const [title, icon, [hour, minute]] of dayParts(choices)) {
    const moment = new Date(year, month - 1, date, hour, minute)
    if (moment <= now) continue
    blocks.push({ item: iso(moment), parent: "hours", title, detail: `${hour}:${two(minute)}`, icon, class: "bg-tile" })
  }
  return blocks
}


/** The page that a route names, or nil for the first page: the tiles of the front tab, Pick Date or one of its days,
 * under the base `tab/` while the front tab is snoozed. */
function page(route, now, choices) {
  const base = route.startsWith("tab") ? "tab/" : ""
  const rest = route.slice(base.length)
  if (rest === "date") return days(now, choices, base)
  if (rest.startsWith("date/")) return hours(route, now, choices)
  if (route === "tab") return sheet(now, choices, frontTab()?.title || "The front tab", "", base)
  return null
}

/** The value of the first line `key=` of an answer, unescaped. */
function field(text, key) {
  const line = (text || "").split("\n").find((line) => line.startsWith(`${key}=`))
  return line === undefined ? "" : unescaped(line.slice(key.length + 1))
}

/** A value of a block with each `\n` and `\\` read back. */
function unescaped(value) {
  return value.replace(/\\(n|\\)/g, (_, mark) => (mark === "n" ? "\n" : "\\"))
}

/** The front tab of the browser in front, as its app, url and title, or nil when no browser that Openspot reads is in
 * front. */
function frontTab() {
  const app = field(openspot.call(["front", "app"]).stdout, "app")
  if (!app) return null
  const read = openspot.call(["browser", "tab", app])
  const url = read.code === 0 ? field(read.stdout, "url") : ""
  return url ? { app, url, title: field(read.stdout, "title") } : null
}

/** Each snoozed item, from the timers of the spot: its id, its time or someday, and the inputs of its way back. */
function snoozed() {
  const text = openspot.call(["timer", "list"]).stdout || ""
  return text.split("\n\n").filter((block) => block.startsWith("item=")).map((block) => {
    const item = { id: field(block, "item"), at: field(block, "at") }
    for (const key of ["url", "text", "file", "title", "browser"]) item[key] = field(block, `input.${key}`)
    return item
  })
}

/** The words of a snoozed item's time, such as Thu Nov 26, 9:00, or Someday. */
function when(at) {
  if (at === "someday") return "Someday"
  const date = new Date(at)
  if (isNaN(date)) return at
  return `${date.toLocaleDateString("en-US", { weekday: "short", month: "short", day: "numeric" })}, ${date.getHours()}:${two(date.getMinutes())}`
}

/** The last part of a path. */
function base(path) {
  return path.split("/").filter(Boolean).pop() || path
}

/** The words that name an item: its title, else its link, the first line of its text or the name of its file. */
function named(item) {
  return item.title || item.url || (item.text ? item.text.split("\n")[0] : "") || base(item.file)
}

/** The row of a snoozed item, which hands its value on with Tab. */
function row(item) {
  const row = { item: item.id, title: named(item), detail: when(item.at) }
  if (item.url) {
    row.url = item.url
    const site = /^(https?:\/\/[^/]+)/.exec(item.url)
    row.icon = site ? `${site[1]}/favicon.ico` : "link"
  } else if (item.file) {
    row.file = item.file
    row.icon = "doc"
  } else {
    row.text = item.text
    row.icon = "text.quote"
  }
  return row
}

/** The first page: Snooze Current Tab, pinned, while a browser is in front, then each snoozed item. */
function list(text = "") {
  const blocks = [{ button: "remove", title: "Remove", shortcut: "cmd+backspace" }, { button: "copy", title: "Copy" }]
  const tab = frontTab()
  if (tab) blocks.push({ item: "current", title: "Snooze Current Tab", detail: tab.title || tab.url, icon: "moon.zzz", pin: "top", hides: "remove", route: "tab", "route.title": tab.title || "The front tab" })
  const query = text.trim().toLowerCase()
  for (const item of snoozed()) {
    const shown = row(item)
    if (query && !`${shown.title} ${shown.detail}`.toLowerCase().includes(query)) continue
    blocks.push(shown)
  }
  return blocks
}

/** The moment of a pressed tile or part of a day, or someday. */
function untilOf(item, choices) {
  if (item.includes("T") || item === "someday") return item
  const moment = times(new Date(), choices)[item]
  if (!moment) throw new Error(`Snooze has no tile ${item}. Use hour, later, evening, tomorrow, weekend, week or month.`)
  return iso(moment)
}

/** Adds a timer that brings the inputs back at the moment. */
function remember(until, inputs) {
  const words = ["timer", "add", until, "back"]
  for (const [key, value] of Object.entries(inputs)) if (value) words.push(`${key}=${value}`)
  const added = openspot.call(words)
  if (added.code !== 0) throw new Error((added.stderr || "").trim() || "Snooze could not keep the time.")
}

/** Snoozes a link until the moment, and closes the front tab when it shows the link. */
async function snoozeLink(until, url, title, env) {
  const tab = frontTab()
  remember(until, { url, title, browser: tab?.app })
  if (tab?.url !== url) return env.toast("Snoozed the link.")
  openspot.call(["browser", "close", tab.app, "--url", url])
  await env.toast("Snoozed the tab.")
}

/** Snoozes each file until the moment, each with a timer of its own. */
async function snoozeFiles(until, files, env) {
  const paths = [].concat(files).filter(Boolean)
  for (const file of paths) remember(until, { file, title: base(file) })
  await env.toast(paths.length === 1 ? "Snoozed the file." : `Snoozed ${paths.length} files.`)
}

/** Brings an item back: into Snooze's timeline, and a link into its browser too. */
async function bringBack(item, env) {
  const kind = item.url ? "url" : item.file ? "file" : "text"
  openspot.call(["timeline", "add", `${kind}=${item[kind]}`, `title=${named(item)}`])
  if (kind === "url") {
    openspot.call(["browser", "open", item.url, ...(item.browser ? ["--app", item.browser] : [])])
    return env.toast(`Opened ${named(item)} again.`)
  }
  await env.toast(`${named(item)} is back. Press \`⌘Y\` on Snooze to find it.`)
}

/** Brings the snoozed item with the id back now, and forgets its timer. */
async function bringBackNow(id, env) {
  const item = snoozed().find((item) => item.id === id)
  if (!item) return
  openspot.call(["timer", "remove", id])
  await bringBack(item, env)
}

/** Shows the list of snoozed items or a page; typed text narrows the list, or the tiles while the sheet answers another
 * spot or the front tab; pick shows the tiles under the title of what is snoozed; at gives the moment of a tile as
 * `until` with no sheet. A press of a tile or a part of a day gives its moment or `someday` as `until` to the spot that
 * asked, or snoozes the front tab until then; a press of an item brings it back now. Each chip action snoozes its link,
 * text or files until its tile; back brings an item back when its timer ends. */
export default {
  async show({ route = "", for: asking = "" }, env) {
    const now = new Date()
    return page(route, now, choices(env.settings)) ?? (asking ? sheet(now, choices(env.settings)) : list())
  },
  async "sheet.text"({ value = "", route = "", for: asking = "" }, env) {
    const now = new Date()
    if (route === "tab" || (asking && !route)) return sheet(now, choices(env.settings), "", value, route ? "tab/" : "")
    return page(route, now, choices(env.settings)) ?? list(value)
  },
  async pick({ title }, env) {
    return sheet(new Date(), choices(env.settings), title)
  },
  async at({ tile }, env) {
    const moment = times(new Date(), choices(env.settings))[tile]
    if (!moment) throw new Error(`Snooze has no tile ${tile}. Use hour, later, evening, tomorrow, weekend, week or month.`)
    return { until: iso(moment) }
  },
  async press({ item, route = "", for: asking = "" }, env) {
    if (!item || item === "current" || item === "date" || item.startsWith("date/") || item.startsWith("tab/")) return
    if (asking) return { until: untilOf(item, choices(env.settings)) }
    if (!route.startsWith("tab")) return bringBackNow(item, env)
    const tab = frontTab()
    if (!tab) throw new Error("No browser tab is in front. Open the panel over Safari, Chrome or Arc, and snooze the tab again.")
    remember(untilOf(item, choices(env.settings)), { url: tab.url, title: tab.title, browser: tab.app })
    openspot.call(["browser", "close", tab.app, "--url", tab.url])
    await env.toast("Snoozed the tab.")
  },
  async snooze(_, env) {
    openspot.call(["spot", "push", "snooze", "tab"])
  },
  async remove({ item }) {
    if (item && item !== "current") openspot.call(["timer", "remove", item])
  },
  async copy({ item }, env) {
    const found = snoozed().find((snoozed) => snoozed.id === item)
    if (!found) return
    const copied = openspot.call(["clipboard", "copy"], found.url || found.text || found.file)
    if (copied.code !== 0) throw new Error((copied.stderr || "").trim() || "Snooze could not copy it.")
    await env.toast("Copied.")
  },
  async wake(_, env) {
    for (const item of snoozed()) {
      openspot.call(["timer", "remove", item.id])
      await bringBack(item, env)
    }
  },
  async back(input, env) {
    await bringBack(input, env)
  },
  async tomorrow({ url, title }, env) {
    await snoozeLink(untilOf("tomorrow", choices(env.settings)), url, title, env)
  },
  async weekend({ url, title }, env) {
    await snoozeLink(untilOf("weekend", choices(env.settings)), url, title, env)
  },
  async week({ url, title }, env) {
    await snoozeLink(untilOf("week", choices(env.settings)), url, title, env)
  },
  async "text-tomorrow"({ text, title }, env) {
    remember(untilOf("tomorrow", choices(env.settings)), { text, title })
    await env.toast("Snoozed the text.")
  },
  async "text-weekend"({ text, title }, env) {
    remember(untilOf("weekend", choices(env.settings)), { text, title })
    await env.toast("Snoozed the text.")
  },
  async "text-week"({ text, title }, env) {
    remember(untilOf("week", choices(env.settings)), { text, title })
    await env.toast("Snoozed the text.")
  },
  async "files-tomorrow"({ file }, env) {
    await snoozeFiles(untilOf("tomorrow", choices(env.settings)), file, env)
  },
  async "files-weekend"({ file }, env) {
    await snoozeFiles(untilOf("weekend", choices(env.settings)), file, env)
  },
  async "files-week"({ file }, env) {
    await snoozeFiles(untilOf("week", choices(env.settings)), file, env)
  },
}
