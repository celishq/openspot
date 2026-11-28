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
 * when one is given. Pick Date opens the page where the person types a time. Typed text keeps the tiles whose title
 * holds it, after a first tile of the moment it names. */
function sheet(now, choices, title, text = "") {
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
    if (id === "date") tile.route = "date"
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

/** The Pick Date page: the next twelve days as tiles, each with its weekday and its date. A day is offered
 * while one of its parts is still to come. */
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

/** Shows the sheet or a page of Pick Date; typed text narrows the sheet and names a moment of its own; pick shows the
 * sheet under the title of what is snoozed; at gives the moment of a tile as `until` with no sheet; a press of a tile, or
 * of a part of a picked day, gives its moment or `someday` as `until`. */
export default {
  async show({ route = "" }, env) {
    const now = new Date()
    if (route === "date") return days(now, choices(env.settings))
    if (route.startsWith("date/")) return hours(route, now, choices(env.settings))
    return sheet(now, choices(env.settings))
  },
  async "sheet.text"({ value = "", route = "" }, env) {
    const now = new Date()
    if (route === "date") return days(now, choices(env.settings))
    if (route.startsWith("date/")) return hours(route, now, choices(env.settings))
    return sheet(now, choices(env.settings), "", value)
  },
  async pick({ title }, env) {
    return sheet(new Date(), choices(env.settings), title)
  },
  async at({ tile }, env) {
    const moment = times(new Date(), choices(env.settings))[tile]
    if (!moment) throw new Error(`Snooze has no tile ${tile}. Use hour, later, evening, tomorrow, weekend, week or month.`)
    return { until: iso(moment) }
  },
  async press({ item }, env) {
    if (!item || item.startsWith("date")) return
    const until = item.includes("T") ? item : item === "someday" ? "someday" : iso(times(new Date(), choices(env.settings))[item])
    return { until }
  },
}
