const SQL = `SELECT blob1 AS event,
  blob4 AS source,
  toStartOfDay(timestamp) AS day,
  SUM(_sample_interval) AS count,
  sumIf(_sample_interval, timestamp > NOW() - INTERVAL '1' DAY) AS recent
FROM openspot_usage
WHERE timestamp > NOW() - INTERVAL '30' DAY
GROUP BY event, source, day
ORDER BY event, day
FORMAT JSON`

const USERS_SQL = `SELECT toStartOfDay(timestamp) AS day,
  count(DISTINCT blob5) AS count
FROM openspot_usage
WHERE blob1 = 'site.update.check' AND blob5 != '' AND timestamp > NOW() - INTERVAL '30' DAY
GROUP BY day
ORDER BY day
FORMAT JSON`

const DAYS = 30
const TREND = 16
const LEAD = "site.download"
const USERS = "site.update.user"
const KEY = ["site.download", USERS, "site.download.update"]
const NAMES = {
  "site.download": "Downloads",
  "site.download.update": "Updates",
  [USERS]: "Daily users",
  "site.update.check": "Update checks",
  "relay.message": "Relay messages",
  "relay.connection.opened": "Relay connections",
  "relay.connection.closed": "Closed connections",
}
const SHORT = { [USERS]: "Users" }

/** The UTC days of the last 30, oldest first, as `YYYY-MM-DD`. */
function days(now) {
  return Array.from({ length: DAYS }, (_, index) => new Date(now.getTime() - (DAYS - 1 - index) * 86400000).toISOString().slice(0, 10))
}

/** The event of a row: a download from the website keeps `site.download`, and one by an update is `site.download.update`. */
function eventName(row) {
  return row.event === "site.download" && row.source !== "website" ? "site.download.update" : row.event
}

/** The rows of daily users, one for each UTC day, whose count of the last day is that of yesterday, the last whole day. */
function users(rows, now) {
  const yesterday = new Date(now.getTime() - 86400000).toISOString().slice(0, 10)
  return rows.map((row) => ({ event: USERS, day: row.day, count: row.count, recent: String(row.day).startsWith(yesterday) ? row.count : 0 }))
}

/** Each event's daily counts, its count of the last 24 hours, its 30-day total and its change on the daily average. */
function events(rows, now) {
  const span = days(now)
  const found = new Map()
  for (const row of rows) {
    const name = eventName(row)
    const event = found.get(name) ?? { name, title: NAMES[name] ?? name, series: span.map(() => 0), recent: 0 }
    const index = span.indexOf(String(row.day).slice(0, 10))
    if (index >= 0) event.series[index] += Number(row.count)
    event.recent += Number(row.recent)
    found.set(name, event)
  }
  return [...found.values()].map((event) => {
    const month = event.series.reduce((sum, count) => sum + count, 0)
    const average = (month - event.recent) / (DAYS - 1)
    return { ...event, month, change: average > 0 ? Math.round((event.recent / average - 1) * 100) : null }
  })
}

/** A count in at most four characters, such as `172`, `2.9k` or `70k`. */
function count(value) {
  if (value >= 10000) return `${Math.round(value / 1000)}k`
  if (value >= 1000) return `${(value / 1000).toFixed(1)}k`
  return String(value)
}

/** A change as `↑34%` or `↓8%`, or `New` when there was no average. */
function change(value) {
  return value === null ? "New" : `${value >= 0 ? "↑" : "↓"}${Math.abs(value)}%`
}

/** The blocks of one key figure: its name, its count of 24 hours, its change and its trend, each on one line. */
function figure(event, parent) {
  const id = `figure-${event.name}`
  return [
    { box: id, parent, class: "gap-1 min-w-0" },
    { text: `${id}-name`, parent: id, class: "font-detail text-secondary truncate", value: SHORT[event.name] ?? event.title },
    { text: `${id}-count`, parent: id, class: "font-number tabular-nums truncate", value: count(event.recent) },
    { text: `${id}-change`, parent: id, class: "font-detail truncate", value: change(event.change), color: event.change !== null && event.change < 0 ? "bad" : "good" },
    { number: `${id}-trend`, parent: id, variant: "series", class: "h-8 bg-transparent large:grow", display: "", value: event.series.slice(-TREND) },
  ]
}

/** The line under an event: its last day and its 30 days, which for daily users is their average a day. */
function eventDetail(event) {
  if (event.name === USERS) return `${count(event.recent)} yesterday · ${count(Math.round(event.month / DAYS))} a day`
  return `${count(event.recent)} in 24 h · ${count(event.month)} in 30 days`
}

/** The frame of the dashboard for these rows at this time: the card, the key figures, the lead's chart and every event. */
function dashboard(rows, now) {
  const all = events(rows, now)
  if (!all.length) return [{ item: "none", title: "No usage yet" }]
  const lead = all.find((event) => event.name === LEAD) ?? all[0]
  const key = KEY.map((name) => all.find((event) => event.name === name)).filter(Boolean)
  return [
    { frame: "", class: "gap-section", detail: `${count(lead.recent)} ${lead.title.toLowerCase()} in 24 h` },

    { box: "lead", class: "hidden small:flex wide:flex square:flex strip:flex card:grow gap-1 small:items-center small:justify-center wide:justify-center strip:flex-row strip:items-center strip:gap-inner" },
    { box: "lead-words", parent: "lead", class: "gap-1 min-w-0 strip:shrink-0" },
    { text: "lead-name", parent: "lead-words", class: "hidden square:flex font-title font-semibold truncate", value: lead.title },
    { text: "lead-count", parent: "lead-words", class: "hidden small:flex square:flex font-number small:font-title tabular-nums truncate small:text-center", value: count(lead.recent) },
    { text: "lead-unit", parent: "lead-words", class: "hidden small:flex square:flex font-detail text-secondary truncate small:text-center", value: "in 24 h" },
    { text: "lead-line", parent: "lead-words", class: "hidden wide:flex strip:flex font-title font-semibold truncate", value: `${count(lead.recent)} ${lead.title.toLowerCase()}` },
    { text: "lead-change", parent: "lead-words", class: "hidden wide:flex square:flex strip:flex font-detail truncate", value: lead.change === null ? "New" : `${change(lead.change)} on average`, color: lead.change !== null && lead.change < 0 ? "bad" : "good" },
    { number: "lead-trend", parent: "lead", variant: "series", class: "hidden square:flex strip:flex grow", display: "", value: lead.series },

    { box: "figures", class: "grid grid-cols-3 gap-inner small:hidden wide:hidden square:hidden strip:hidden large:grow" },
    ...key.flatMap((event) => figure(event, "figures")),

    { box: "chart", class: "card:hidden flex-row items-end gap-inner" },
    { box: "chart-words", parent: "chart", class: "gap-1 min-w-0 shrink-0" },
    { text: "chart-total", parent: "chart-words", class: "font-number tabular-nums truncate", value: count(lead.month) },
    { text: "chart-name", parent: "chart-words", class: "font-detail text-secondary truncate", value: lead.title },
    { text: "chart-span", parent: "chart-words", class: "font-detail text-secondary truncate", value: "in 30 days" },
    { number: "chart-trend", parent: "chart", variant: "series", class: "grow h-16 bg-transparent", display: "", value: lead.series },

    { box: "events", role: "list", recents: false, class: "card:hidden" },
    { text: "events-head", parent: "events", class: "font-section", value: "Events" },
    ...all.sort((a, b) => b.month - a.month).map((event) => ({ item: event.name, parent: "events", title: event.title, detail: eventDetail(event) })),
  ]
}

/** The rows that openspot.sh answers for `sql`, or the fault item that says why it gave none. */
async function query(sql, env) {
  let answer
  try {
    answer = await env.fetch("https://openspot.sh/analytics/sql", { method: "POST", body: sql, authorize: true })
  } catch (error) {
    return { fault: { item: "fault", title: "Can't read the usage", detail: error.message } }
  }
  if (!answer.ok) {
    const text = await answer.text()
    let reason = text.split("\n")[0]
    try {
      reason = JSON.parse(text).error ?? reason
    } catch {}
    return { fault: { item: "fault", title: `openspot.sh answered ${answer.status}`, detail: reason } }
  }
  return { rows: (await answer.json()).data }
}

export default {
  async show(_, env) {
    const [usage, daily] = await Promise.all([query(SQL, env), query(USERS_SQL, env)])
    const fault = usage.fault ?? daily.fault
    if (fault) return [fault]
    const now = new Date()
    return dashboard([...usage.rows, ...users(daily.rows, now)], now)
  },
}
