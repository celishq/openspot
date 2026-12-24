/** The longest timer, 24 hours in seconds. */
const longest = 86400

/** The seconds that Add 5 Minutes adds. */
const extra = 300

/** What a start says when its words hold no time, or too much of it. */
const faults = {
  none: "Type how long, such as 10m tea.",
  long: "A timer lasts 24 hours at most. For longer, use Reminders.",
}

/** The seconds of each unit, by its first letter. */
const units = { h: 3600, m: 60, s: 1 }

/** One length, such as `10m`, `1.5 hours` or `90 sec`. */
const lengthPattern = /(\d+(?:[.,]\d+)?)[\s-]*(hours?|hrs?|h|minutes?|mins?|m|seconds?|secs?|s)(?!\p{L})/giu

/** Words with a spoken length written in digits, such as `an hour and a half` as `1.5 hours`. */
function spelled(text) {
  return text
    .replace(/\bthree quarters of an hour\b/gi, "45m")
    .replace(/\b(?:a )?quarter (?:of an )?hour\b/gi, "15m")
    .replace(/\b(\d+|an?) and a half (?=(hour|minute)s?\b)/gi, (_, count) => `${Number(count) || 1}.5 `)
    .replace(/\b(\d+|an?) (hour|minute)s? and a half\b/gi, (_, count, unit) => `${Number(count) || 1}.5 ${unit}s`)
    .replace(/\b(?:a )?half (?:an )?(hour|minute)\b/gi, "0.5 $1")
    .replace(/\ban? (?=(hour|minute)\b)/gi, "1 ")
    .replace(/\b(\d+) ?(?:hours?|hrs?|h) ?(\d{1,2})(?=\s|$)/gi, "$1h $2m")
}

/** A name with the small words around it gone, and its first letter large. */
function named(text) {
  let name = text.replace(/\s+/g, " ").trim()
  for (let last = ""; last !== name; ) {
    last = name
    name = name.replace(/^(for|in|of|and|to|called|named|an?|the)(\s+|$)/i, "").replace(/(^|\s+)(for|in|and|called|named)$/i, "").trim()
  }
  return name.charAt(0).toUpperCase() + name.slice(1)
}

/** Words with the command, the word timer and what leads to it gone, such as `for 5m` of `set a timer for 5m`. */
function bare(text) {
  return String(text || "")
    .replace(/(^|\s)\/timer(?=\s|$)/i, " ")
    .replace(/(^|\s)(?:(?:set|start|make)\s+)?(?:an?\s+|the\s+)?timer(?=\s|$)/i, " ")
    .replace(/^\s*(?:set|start|make)\s+(?:an?\s+)?(?=\d|half|quarter)/i, "")
    .replace(/\s+/g, " ").trim()
}

/** The timer that words such as `10m tea` ask for, as its seconds and its name, or null when they hold no length. A
 * number alone at the start counts minutes, and an end time gives no length. */
function lengthOf(words) {
  if (/(^|\s)(until|till)(\s|$)/i.test(words)) return null
  const text = spelled(words)
  let seconds = 0
  const rest = text.replace(lengthPattern, (_, count, unit) => {
    seconds += Number(count.replace(",", ".")) * units[unit[0].toLowerCase()]
    return " "
  })
  if (Math.round(seconds) > 0) return { seconds: Math.round(seconds), name: named(rest) }
  const number = rest === text ? /^(?:(?:for|in)\s+)?(\d+)(?=\s|$)/i.exec(text) : null
  return number && Number(number[1]) ? { seconds: Number(number[1]) * 60, name: named(text.slice(number[0].length)) } : null
}

/** The timer that words such as `tea until 15:30` ask for, or null. The longest run of words after `until` that names a
 * time is the time, and the rest is the name. A lone number is an hour. A time that has passed is the next one: 12 hours
 * later when it can be both a.m. and p.m., or else tomorrow. */
async function untilOf(words, now, env) {
  const match = /^(.*?)(?:^|\s)(?:until|till)\s+(.+)$/i.exec(words)
  if (!match) return null
  const said = match[2].split(" ")
  const runs = said.map((_, index) => said.slice(0, said.length - index).join(" "))
  const asHour = (run) => (/^\d{1,2}$/.test(run) && Number(run) < 24 ? `${run}:00` : run)
  const read = openspot.blocks(await env.date.read(undefined, { stdin: runs.map(asHour).join("\n") }).catch(() => ""))
  const times = runs.map((run) => ({ run, block: read.find((block) => block.words === asHour(run) && block.at && block.time !== "false") }))
  const found = times.find(({ block }) => block)
  if (!found) return null
  let seconds = Math.ceil((new Date(found.block.at) - now) / 1000)
  if (seconds <= 0) seconds += /^([1-9]|1[0-2])(:\d\d)?$/.test(found.run) ? longest / 2 : longest
  if (seconds <= 0) seconds += longest / 2
  if (seconds <= 0) return null
  return { seconds, name: named(`${match[1]} ${said.slice(found.run.split(" ").length).join(" ")}`) }
}

/** The timer that typed words ask for, or null. */
async function asked(text, now, env) {
  const words = bare(text)
  return words ? (await untilOf(words, now, env)) ?? lengthOf(words) : null
}

/** Two digits. */
function two(number) {
  return String(number).padStart(2, "0")
}

/** A length in words, such as `1 hour 30 minutes`. */
function lengthWords(seconds) {
  const parts = [[Math.floor(seconds / 3600), "hour"], [Math.floor(seconds / 60) % 60, "minute"], [seconds % 60, "second"]]
  return parts.filter(([count]) => count).map(([count, unit]) => `${count} ${unit}${count === 1 ? "" : "s"}`).join(" ")
}

/** Seconds as the countdown writes them, such as `3:42`. */
function clock(seconds) {
  const minutes = Math.floor(seconds / 60)
  return minutes < 60 ? `${minutes}:${two(seconds % 60)}` : `${Math.floor(minutes / 60)}:${two(minutes % 60)}:${two(seconds % 60)}`
}

/** The time of day, as the region of the Mac writes it. */
function hour(date, env) {
  return date.toLocaleTimeString(env.locale, { hour: "numeric", minute: "2-digit" })
}

/** A moment as ISO 8601 with whole seconds. */
function iso(time) {
  return new Date(Math.ceil(time / 1000) * 1000).toISOString().replace(".000Z", "Z")
}

/** The timers, the next to end first and the paused ones last. Openspot's own timers are the only record: a paused one
 * waits for `someday` and holds the seconds it has left. */
async function timers(env) {
  return openspot.blocks(await env.timer.list()).filter((block) => block.item).map((block) => ({
    id: block.item,
    key: block["input.key"],
    name: block["input.name"] || "",
    seconds: Number(block["input.seconds"]),
    end: block.at === "someday" ? null : new Date(block.at),
    left: Number(block["input.left"] || 0),
  }))
}

/** The words that name a timer: its name, or its length. */
function titleOf(timer) {
  return timer.name || lengthWords(timer.seconds)
}

/** Keeps a timer that ends at `end`, or one that waits with `left` seconds. */
async function keep({ key, name, seconds }, { end, left }, env) {
  await env.timer.add(end ? iso(end) : "someday", "ring", { key, seconds: String(seconds), ...(name ? { name } : {}), ...(end ? { end: iso(end) } : { left: String(left) }) })
}

/** Puts a changed timer in the place of the one kept, which goes last, so a failure never loses it. */
async function change(timer, next, env) {
  await keep(timer, next, env)
  await env.timer.remove(timer.id)
}

/** The change that runs now. The next one waits for it, so two quick presses never act on the same old timer. */
let turn = Promise.resolve()

/** Changes the timer that a press is on, once each earlier change is done. A timer that has ended changes nothing. */
function changePressed(input, env, act) {
  const next = turn.then(async () => {
    const timer = (await timers(env)).find((timer) => timer.key === input["openspot.item"])
    if (timer) await act(timer, env)
  })
  turn = next.catch(() => {})
  return next
}

/** The seconds that a timer has left. */
function leftOf(timer, now) {
  return timer.end ? Math.max(0, Math.ceil((timer.end - now) / 1000)) : timer.left
}

/** Starts the timer that words ask for, and says when it ends. */
async function start(text, env) {
  const now = Date.now()
  const timer = await asked(text, now, env)
  if (!timer) throw new Error(faults.none)
  if (timer.seconds > longest) throw new Error(faults.long)
  const key = `t${now.toString(36)}${Math.floor(Math.random() * 1296).toString(36)}`
  const end = now + timer.seconds * 1000
  await keep({ key, ...timer }, { end }, env)
  await env.notify(`${titleOf(timer)} ends at ${hour(new Date(end), env)}.`)
}

/** Pauses a timer that runs, or resumes one that waits. */
async function toggle(timer, env) {
  const now = Date.now()
  const left = leftOf(timer, now)
  await change(timer, timer.end ? { left } : { end: now + left * 1000 }, env)
}

/** Gives a timer five more minutes. */
async function extend(timer, env) {
  const now = Date.now()
  const left = Math.min(leftOf(timer, now) + extra, longest)
  await change(timer, timer.end ? { end: now + left * 1000 } : { left }, env)
}

/** The row of the timer that typed words ask for, or none. */
async function newRow(text, env) {
  const now = Date.now()
  const timer = await asked(text, now, env)
  if (!timer) return []
  if (timer.seconds > longest) return [{ item: "long", title: "A timer lasts 24 hours at most", detail: "For longer, use Reminders", icon: "exclamationmark.triangle", selectable: "false" }]
  const end = `Ends ${hour(new Date(now + timer.seconds * 1000), env)}`
  return [{ item: "new", title: timer.name || `Start ${lengthWords(timer.seconds)}`, detail: timer.name ? `${lengthWords(timer.seconds)} · ${end}` : end, icon: "plus.circle", "data.words": bare(text), children: [{ button: "press", title: "Start" }] }]
}

/** The row of a kept timer, whose time counts down by itself. */
function timerRow(timer, env) {
  const time = { number: `${timer.key}.left`, ...(timer.end ? { until: iso(timer.end) } : { display: clock(timer.left) }) }
  return {
    item: timer.key, title: titleOf(timer), detail: timer.end ? `Ends ${hour(timer.end, env)}` : "Paused", icon: timer.end ? "timer" : "pause.circle", close: "false",
    children: [
      time,
      { button: "press", title: timer.end ? "Pause" : "Resume", close: "false" },
      { button: "extend", title: "Add 5 Minutes", icon: "goforward.5", scope: "item", close: "false" },
      { button: "cancel", title: "Cancel", icon: "xmark.circle", shortcut: "cmd+backspace", scope: "item", close: "false" },
    ],
  }
}

/** The rows of the presets, from the settings. */
function presetRows(env) {
  return String(env.settings.presets ?? "").split(",").map((words) => ({ words: words.trim(), timer: lengthOf(bare(words)) })).filter(({ timer }) => timer && timer.seconds <= longest).map(({ words, timer }, index) => (
    { item: `preset.${index}`, title: titleOf(timer), ...(timer.name ? { detail: lengthWords(timer.seconds) } : {}), icon: "play.circle", "data.words": words, children: [{ button: "press", title: "Start" }] }
  ))
}

/** A titled section of the list, or nothing when it has no row. */
function section(id, title, rows) {
  return rows.length ? [{ text: `${id}-head`, parent: "list", class: "font-section", value: title }, { box: id, parent: "list", children: rows }] : []
}

/** What the card and the menu bar show of the timer that ends first: its name, its time and how many more there are. */
function glance(kept, env) {
  if (!kept.length) return []
  const [first] = kept
  const more = kept.length > 1 ? `+${kept.length - 1} more` : ""
  const time = first.end ? { until: iso(first.end) } : { value: clock(first.left) }
  return [
    { box: "card", class: "sheet:hidden menubar:hidden grow justify-between gap-1", children: [
      { text: "card-name", class: "font-title truncate small:hidden", value: titleOf(first) },
      { box: "card-foot", class: "flex-row items-center justify-between gap-2 small:grow small:justify-center", children: [
        { text: "card-end", class: "font-detail text-secondary truncate small:hidden", value: more || (first.end ? hour(first.end, env) : "Paused") },
        { text: "card-left", class: "font-detail tabular-nums px-2 py-0.5 rounded-full bg-current/15 shrink-0", ...time },
      ] },
    ] },
    ...(first.end ? [{ number: "bar", class: "hidden menubar:flex", ...(first.name ? { title: first.name.length > 20 ? `${first.name.slice(0, 19).trim()}…` : first.name } : {}), until: iso(first.end) }] : []),
  ]
}

/** The whole answer: the card, the menu bar and the sheet, whose rows typed text narrows. */
async function page(env, text = "") {
  const kept = await timers(env)
  const typed = text.trim().toLowerCase()
  const matching = (rows) => rows.filter((row) => !typed || row.title.toLowerCase().includes(typed))
  return [
    { frame: "", detail: kept.length ? "" : "Start a timer", active: String(kept.some((timer) => timer.end)) },
    ...glance(kept, env),
    { field: "search", variant: "search", placeholder: "Type a timer, such as 10m tea", class: "card:hidden" },
    { box: "list", role: "list", recents: "false", class: "card:hidden" },
    ...(await newRow(text, env)).map((row) => ({ ...row, parent: "list" })),
    ...section("kept", "Timers", matching(kept.map((timer) => timerRow(timer, env)))),
    ...section("presets", "Start", matching(presetRows(env))),
  ]
}

/** Shows the timers, starts one from typed words, a preset, the search or `/timer`, and pauses, extends or cancels one.
 * `ring` runs when a timer ends, and its notification stays until a click. */
export default {
  async show(_, env) {
    return page(env)
  },
  async "openspot.sheet.text"(input, env) {
    return page(env, input["openspot.value"] || "")
  },
  async search(input, env) {
    const query = input["openspot.query"] || ""
    return /(^|\s)\/?timer(\s|$)/i.test(query) ? newRow(query, env) : []
  },
  async command(input, env) {
    if (!bare(input["openspot.text"])) return page(env)
    await start(input["openspot.text"], env)
  },
  async start({ words }, env) {
    if (!words?.trim()) return [{ form: "start", title: "Start a Timer" }, { field: "words", title: "Timer", placeholder: "10m tea", required: "true" }]
    await start(words, env)
  },
  async press(input, env) {
    const words = input["openspot.item.data.words"]
    if (words) return start(words, env)
    return changePressed(input, env, toggle)
  },
  async extend(input, env) {
    return changePressed(input, env, extend)
  },
  async cancel(input, env) {
    return changePressed(input, env, (timer) => env.timer.remove(timer.id))
  },
  async ring({ key, name, seconds, end }, env) {
    const isLate = Date.now() - new Date(end) > 60000
    await env.notify(name ? `${name} is done.` : `Time’s up: ${lengthWords(seconds)}.`, { id: key, timeout: "24h", ...(isLate ? { detail: `It ended at ${hour(new Date(end), env)}.` } : {}) })
    return page(env)
  },
}
