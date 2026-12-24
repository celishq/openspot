/** The longest timer, 24 hours in seconds. */
const longest = 86400

/** The seconds that Add 5 Minutes adds. */
const extra = 300

/** What a start says when its words hold no time, or too much of it. */
const faults = {
  none: "Type how long, such as 10m tea.",
  long: "A timer lasts 24 hours at most. For longer, use Reminders.",
}

/** The most words of a length, such as `2 hours and 30 minutes and 5 seconds`. */
const longestLength = 8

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

/** What `openspot date read` says of each line, by the line. */
async function read(lines, env) {
  const blocks = lines.length ? openspot.blocks(await env.date.read(undefined, { stdin: lines.join("\n") })) : []
  return new Map(blocks.map((block) => [block.words, block]))
}

/** Each run of words that could be a length, the longest first, with the words around it. */
function runsOf(text) {
  const words = text.split(" ")
  const bareWords = words.map((word) => word.replace(/^[("'[]+|[.,;:!?)"'\]]+$/g, ""))
  const sizes = Array.from({ length: Math.min(words.length, longestLength) }, (_, index) => index + 1).reverse()
  return sizes.flatMap((size) => words.slice(size - 1).map((_, start) => (
    { run: bareWords.slice(start, start + size).join(" "), rest: [...words.slice(0, start), ...words.slice(start + size)].join(" ") }
  )))
}

/** The timer that each text such as `10m tea` asks for, as its seconds and its name, or null when it holds no length. A
 * number alone at the start counts minutes, and an end time gives no length. */
async function lengthsOf(texts, env) {
  const runs = texts.map((text) => (text && !/(^|\s)(until|till)(\s|$)/i.test(text) ? runsOf(text) : []))
  const known = await read(runs.flat().map(({ run }) => run), env)
  return texts.map((text, index) => {
    const found = runs[index].find(({ run }) => Number(known.get(run)?.seconds))
    if (found) return { seconds: Number(known.get(found.run).seconds), name: named(found.rest) }
    const number = runs[index].length ? /^(?:(?:for|in)\s+)?(\d+)(?=\s|$)/i.exec(text) : null
    return number && Number(number[1]) ? { seconds: Number(number[1]) * 60, name: named(text.slice(number[0].length)) } : null
  })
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
  const known = await read(runs.map(asHour), env)
  const found = runs.map((run) => ({ run, block: known.get(asHour(run)) })).find(({ block }) => block?.at && block.time !== "false")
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
  return words ? (await untilOf(words, now, env)) ?? (await lengthsOf([words], env))[0] : null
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

/** A timer that counts down to `end`, or a paused one that waits with `left` seconds. Openspot's own timers are the only
 * record, so each change adds the timer again under its id. */
class Timer {
  constructor({ id, name = "", seconds, end = null, left = 0 }) {
    Object.assign(this, { id, name, seconds, end, left })
  }

  /** The timer that a block of `openspot timer list` holds. */
  static from(block) {
    const end = block.at === "someday" ? null : new Date(block.at).getTime()
    return new Timer({ id: block.item, name: block["input.name"], seconds: Number(block["input.seconds"]), end, left: Number(block["input.left"] || 0) })
  }

  /** Its name, or its length. */
  get title() {
    return this.name || lengthWords(this.seconds)
  }

  /** The seconds it has left. */
  leftAt(now) {
    return this.end ? Math.max(0, Math.ceil((this.end - now) / 1000)) : this.left
  }

  /** The timer paused when it runs, or running when it's paused. */
  toggled(now) {
    const left = this.leftAt(now)
    return new Timer({ ...this, ...(this.end ? { end: null, left } : { end: now + left * 1000 }) })
  }

  /** The timer with five more minutes. */
  extended(now) {
    const left = Math.min(this.leftAt(now) + extra, longest)
    return new Timer({ ...this, ...(this.end ? { end: now + left * 1000 } : { left }) })
  }

  /** Keeps it, in the place of the one with its id. */
  async keep(env) {
    const time = this.end ? iso(this.end) : "someday"
    const state = this.end ? { end: time } : { left: String(this.left) }
    await env.timer.add(time, "ring", { id: this.id, seconds: String(this.seconds), ...(this.name ? { name: this.name } : {}), ...state }, { id: this.id })
  }
}

/** The timers, the one with the least time left first, so that a pause keeps its place and the same key resumes it. */
async function timers(env) {
  const now = Date.now()
  return openspot.blocks(await env.timer.list()).filter((block) => block.item).map(Timer.from).sort((one, other) => one.leftAt(now) - other.leftAt(now))
}

/** The change that runs now. The next one waits for it, so two quick presses never act on the same old timer. */
let turn = Promise.resolve()

/** Changes the timer that a press is on, once each earlier change is done. A timer that has ended changes nothing. */
function changePressed(input, env, act) {
  const id = input["openspot.item.data.timer"] ?? input["openspot.item"]
  const next = turn.then(async () => {
    const timer = (await timers(env)).find((timer) => timer.id === id)
    if (timer) await act(timer)
  })
  turn = next.catch(() => {})
  return next
}

/** Starts the timer that words ask for, and says when it ends. */
async function start(text, env) {
  const now = Date.now()
  const found = await asked(text, now, env)
  if (!found) throw new Error(faults.none)
  if (found.seconds > longest) throw new Error(faults.long)
  const timer = new Timer({ ...found, id: `t${now.toString(36)}${Math.floor(Math.random() * 1296).toString(36)}`, end: now + found.seconds * 1000 })
  await timer.keep(env)
  await env.notify(`${timer.title} ends at ${hour(new Date(timer.end), env)}.`)
}

// Sheet

/** A row that starts a timer from its words. */
function startRow(item, words, { title, detail, icon }) {
  return { item, title, detail, icon, "data.words": words, children: [{ button: "press", title: "Start" }] }
}

/** The row of the timer that typed words ask for, or none. */
async function newRow(text, env) {
  const now = Date.now()
  const timer = await asked(text, now, env)
  if (!timer) return []
  if (timer.seconds > longest) return [{ item: "long", title: "A timer lasts 24 hours at most", detail: "For longer, use Reminders", icon: "exclamationmark.triangle", selectable: "false" }]
  const length = lengthWords(timer.seconds)
  const end = `Ends ${hour(new Date(now + timer.seconds * 1000), env)}`
  return [startRow("new", bare(text), { title: timer.name || `Start ${length}`, detail: timer.name ? `${length} · ${end}` : end, icon: "plus.circle" })]
}

/** When a timer ends, such as `Ends 15:40`, or that it's paused. */
function endWords(timer, env) {
  return timer.end ? `Ends ${hour(new Date(timer.end), env)}` : "Paused"
}

/** The keys of the time that a timer has left, which counts down by itself while it runs. */
function timeOf(timer) {
  return timer.end ? { until: iso(timer.end) } : { value: clock(timer.left) }
}

/** The row of a kept timer in the sheet's list. */
function timerRow(timer, env) {
  return {
    item: timer.id, title: timer.title, detail: endWords(timer, env), icon: timer.end ? "timer" : "pause.circle", close: "false",
    children: [
      { number: `${timer.id}.left`, ...(timer.end ? timeOf(timer) : { display: clock(timer.left) }) },
      { button: "press", title: timer.end ? "Pause" : "Resume", close: "false" },
      { button: "extend", title: "Add 5 Minutes", icon: "goforward.5", scope: "item", close: "false" },
      { button: "stop", title: "Stop", icon: "xmark.circle", shortcut: "cmd+backspace", scope: "item", close: "false" },
    ],
  }
}

/** The presets of the settings, each with its words, in their order. */
async function presets(env) {
  const all = String(env.settings.presets ?? "").split(",").map((words) => words.trim())
  const found = await lengthsOf(all.map(bare), env)
  return all.map((words, index) => ({ words, timer: found[index] && new Timer(found[index]) })).filter(({ timer }) => timer && timer.seconds <= longest)
}

/** The row of a preset, which shows while you type. */
function presetRow({ words, timer }, index) {
  return startRow(`preset.${index}`, words, { title: timer.title, detail: timer.name ? lengthWords(timer.seconds) : undefined, icon: "play.circle" })
}

/** A length as one number and its unit, such as `25` and `min`. */
function short(seconds) {
  if (seconds < 60) return [seconds, "sec"]
  if (seconds % 3600 === 0) return [seconds / 3600, "hr"]
  return [seconds % 60 ? clock(seconds) : seconds / 60, "min"]
}

/** The buttons that start the presets, a big number each, over its name or its unit. On a selected card its key takes
 * the place of that line. */
function presetTiles(place, some, key) {
  return some.map(({ words, timer }, index) => {
    const id = `${place}-preset-${index}`
    const [count, unit] = short(timer.seconds)
    return {
      button: id, title: `Start ${timer.title}`, class: "grow bg-tile rounded-inner py-1.5 strip:py-0.5 justify-center", action: "start", "data.words": words, shortcut: `cmd+${key + index}`, close: "false",
      children: [
        { text: `${id}-count`, class: "font-display h-7 strip:h-5 text-center", value: String(count) },
        { text: `${id}-unit`, class: "font-detail text-secondary text-center truncate card:selected:hidden", value: timer.name || unit },
        { text: `${id}-key`, class: "font-detail text-secondary text-center hidden card:selected:flex", value: `⌘${key + index}` },
      ],
    }
  })
}

/** The buttons of the timer that leads. */
function leadButtons(place, timer) {
  const own = { "data.timer": timer.id, close: "false" }
  return [
    { button: `${place}-toggle`, class: "grow", title: timer.end ? "Pause" : "Resume", action: "toggle", shortcut: "cmd+1", ...own },
    { button: `${place}-stop`, class: "grow bg-bad", title: "Stop", action: "stop", shortcut: "cmd+2", ...own },
  ]
}

/** The timer that ends first, big at the top of the sheet. */
function lead(timer, isOnly, env) {
  return [
    { box: "lead", class: "card:hidden menubar:hidden gap-1", children: [
      { text: "lead-words", class: "font-detail text-secondary text-center truncate", value: `${timer.title} · ${endWords(timer, env)}` },
      { text: "lead-left", class: `font-display h-24 text-center${timer.end ? "" : " text-secondary"}`, ...timeOf(timer) },
      { box: "lead-buttons", class: "flex-row gap-inner", children: leadButtons("lead", timer) },
    ] },
    { button: "lead-extend", title: isOnly ? "Add 5 Minutes" : `Add 5 Minutes to ${timer.title}`, icon: "goforward.5", scope: "spot", action: "extend", "data.timer": timer.id, close: "false" },
  ]
}

/** The sheet before you type: the timer that ends first, the other timers, and the presets. */
function restingSheet(kept, some, env) {
  const [first, ...others] = kept
  return [
    ...(first ? lead(first, !others.length, env) : []),
    ...(others.length ? [{ box: "list", role: "list", recents: "false", class: "card:hidden", children: others.map((timer) => timerRow(timer, env)) }] : []),
    ...(some.length ? [{ box: "presets", class: "card:hidden menubar:hidden menubar:sheet:hidden grid grid-cols-3 gap-inner", children: presetTiles("sheet", some.slice(0, first ? 7 : 9), first ? 3 : 1) }] : []),
  ]
}

/** The sheet while you type: the timer that the words ask for, then the timers and presets whose title holds them. */
async function typedSheet(text, kept, some, env) {
  const typed = text.trim().toLowerCase()
  const rows = [...kept.map((timer) => timerRow(timer, env)), ...some.map(presetRow)].filter((row) => row.title.toLowerCase().includes(typed))
  return [{ box: "list", role: "list", recents: "false", class: "card:hidden", children: [...(await newRow(text, env)), ...rows] }]
}

// Card and menu bar

/** The card of the timer that ends first, in each size: its time leads, with its name beside it. */
function timerCard(kept, env) {
  const [first] = kept
  const more = kept.length > 1 ? ` · +${kept.length - 1}` : ""
  const ink = first.end ? "" : " text-secondary"
  return [
    { box: "tiny", class: "sheet:hidden menubar:hidden strip:hidden square:hidden large:hidden grow justify-center", children: [
      { text: "tiny-left", class: `font-display small:h-6 wide:h-8 small:text-center${ink}`, ...timeOf(first) },
      { text: "tiny-name", class: "font-detail text-secondary truncate small:text-center", value: first.name || endWords(first, env) },
    ] },
    { box: "face", class: "sheet:hidden menubar:hidden small:hidden wide:hidden grow gap-inner", children: [
      { box: "face-top", class: "grow justify-between gap-2 strip:flex-row strip:items-center large:flex-row", children: [
        { box: "face-words", class: "strip:grow large:grow", children: [
          { text: "face-name", class: "font-title truncate", value: first.title },
          { text: "face-end", class: "font-detail text-secondary truncate", value: endWords(first, env) + more },
        ] },
        { text: "face-left", class: `font-display shrink-0 h-14 strip:h-10 strip:w-28 large:w-36 strip:text-right large:text-right${ink}`, ...timeOf(first) },
      ] },
      { box: "face-buttons", class: "square:hidden strip:hidden flex-row gap-inner", children: leadButtons("face", first) },
    ] },
  ]
}

/** The card with no timer: its icon and name on the smallest size, and the presets where it has room for them. The other
 * sizes show Openspot's own card of a spot. */
function emptyCard(some) {
  const tiny = { box: "idle", class: "hidden small:flex grow items-center justify-center gap-0.5", children: [
    { picture: "idle-icon", class: "size-5", value: "timer" },
    { text: "idle-title", class: "font-detail text-secondary", value: "Timer" },
  ] }
  if (!some.length) return [tiny]
  return [
    tiny,
    { box: "start", class: "hidden strip:flex large:flex grow gap-inner strip:flex-row strip:items-center justify-between", children: [
      { box: "start-words", class: "shrink-0", children: [
        { text: "start-title", class: "font-title", value: "Timer" },
        { text: "start-detail", class: "font-detail text-secondary", value: "Start" },
      ] },
      { box: "start-presets", class: "flex-row gap-1.5 strip:w-2/3", children: presetTiles("card", some.slice(0, 3), 1) },
    ] },
  ]
}

/** The time of the running timer that ends first in the menu bar, after its name. */
function menuBar(first) {
  const name = first.name.length > 20 ? `${first.name.slice(0, 19).trim()}…` : first.name
  return { number: "bar", class: "hidden menubar:flex", ...(name ? { title: name } : {}), ...timeOf(first) }
}

/** The whole answer: the card, the menu bar and the sheet. */
async function page(env, text = "") {
  const [kept, some] = [await timers(env), await presets(env)]
  const [first] = kept
  const running = kept.find((timer) => timer.end)
  return [
    { frame: "", class: "sheet:gap-section", detail: first ? "" : "Start a timer", active: String(Boolean(running)) },
    ...(first ? timerCard(kept, env) : emptyCard(some)),
    ...(running ? [menuBar(running)] : []),
    { field: "search", variant: "search", placeholder: "Search or type 10m tea", class: "card:hidden menubar:sheet:hidden" },
    ...(text.trim() ? await typedSheet(text, kept, some, env) : restingSheet(kept, some, env)),
  ]
}

/** Pauses the timer that a press is on, or resumes it. */
function toggle(input, env) {
  return changePressed(input, env, (timer) => timer.toggled(Date.now()).keep(env))
}

/** Shows the timers, starts one from typed words, a preset, the search or `/timer`, and pauses, extends or stops one.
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
  async start(input, env) {
    const words = input.words ?? input["openspot.item.data.words"]
    if (!words?.trim()) return [{ form: "start", title: "Start a Timer" }, { field: "words", title: "Timer", placeholder: "10m tea", required: "true" }]
    await start(words, env)
  },
  async press(input, env) {
    const words = input["openspot.item.data.words"]
    if (words) return start(words, env)
    return toggle(input, env)
  },
  toggle,
  async extend(input, env) {
    return changePressed(input, env, (timer) => timer.extended(Date.now()).keep(env))
  },
  async stop(input, env) {
    return changePressed(input, env, (timer) => env.timer.remove(timer.id))
  },
  async ring({ id, name, seconds, end }, env) {
    const isLate = Date.now() - new Date(end) > 60000
    await env.notify(name ? `${name} is done.` : `Time’s up: ${lengthWords(seconds)}.`, { id, timeout: "24h", ...(isLate ? { detail: `It ended at ${hour(new Date(end), env)}.` } : {}) })
    return page(env)
  },
}
