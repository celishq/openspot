/** Puts what you copied in the last 2 minutes in the panel's field when the panel opens, so Tab hands it to a spot.
 * Keeps each copy in its own timeline for Keep history, unless it is Never, and lists your nine newest copies, newest first, for the float
 * that opens at your text cursor. With Keep a picture of set, each copy keeps a picture of the
 * window or the screen it came from. A password goes nowhere, and a copy of the same value moves its
 * entry to the top, since its key is the value's hash. The peek opens with the sheet, and the copy before your last one is selected, so Return puts it back
 * on the clipboard. Return copies a row, ⌘Return pastes it into the front app, ⌘1 to ⌘9 copy the first nine, ⌘⌫ forgets
 * one with a toast that puts it back, and the last row opens the older ones in the Timeline. With Show in search on,
 * the panel's search lists the three copies that match best. A row holds at most the start of a long text, so a copy
 * pipes the whole value that `timeline get` prints into `clipboard copy`. */

const limit = 9
const shown = 3
const weekdays = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]

/** A 64-bit FNV-1a hash of a text, as 16 hex digits. */
function hash(text) {
  let value = 0xcbf29ce484222325n
  for (let index = 0; index < text.length; index++) value = ((value ^ BigInt(text.charCodeAt(index))) * 0x100000001b3n) & 0xffffffffffffffffn
  return value.toString(16).padStart(16, "0")
}

/** The screen source of each Keep a picture of choice: the front window, or the whole main display. */
const sources = { "The window": "window:front", "The whole screen": "area:0,0,1,1" }

/** The span of a Keep history choice, such as `30d` for `30 days`. */
function keepOf(choice) {
  return `${parseInt(String(choice || "30"), 10) || 30}d`
}

/** Adds what you copied to the timeline: the blocks that `clipboard read` printed, with the key of its value and its
 * span in the first block, before the peek that follows it. */
async function keep(env) {
  if (env.settings.keep === "Never") return
  const copy = (await env.clipboard.read({ blocks: true })).replace(/\n+$/, "")
  if (!copy.trim()) return
  const blocks = copy.split("\n\n")
  const value = blocks[0].split("\n").filter((line) => /^(text|url|file|text\.file)=/.test(line)).join("\n")
  blocks[0] += `\nkey=${hash(value)}\nkeep=${keepOf(env.settings.keep)}`
  const id = String(await env.timeline.add(undefined, { stdin: blocks.join("\n\n") + "\n" })).trim()
  const source = sources[env.settings.pictures]
  if (!id || !source) return
  const picture = await env.screen.shot(source, "-", { bytes: true }).catch(() => null)
  if (picture && picture.length) await env.timeline.picture(id, undefined, { add: true, stdin: picture })
}

/** The entries that `openspot timeline list` printed, each as its keys, its files, its tags and the blocks of its kept
 * peek, which follow it as they are. */
function entries(text) {
  const found = []
  for (const block of text.split("\n\n").filter((block) => block.trim() !== "")) {
    if (block.startsWith("item=")) found.push(entry(block))
    else if (found.length) found[found.length - 1].peek.push(block)
  }
  return found
}

/** One entry block, as its keys, its files, its tags and room for its peek. */
function entry(block) {
  const entry = { files: [], tags: [], peek: [] }
  for (const line of block.split("\n")) {
    const at = line.indexOf("=")
    if (at <= 0) continue
    const key = line.slice(0, at)
    const value = line.slice(at + 1)
    if (key === "file") entry.files.push(value)
    if (key === "tag") entry.tags.push(value)
    if (!(key in entry)) entry[key] = value
  }
  return entry
}

/** The time of an entry, such as `10:12`. */
function time(entry) {
  return (entry.at || "").slice(11, 16)
}

/** The lines of one row, under its parent, with the time words that `when` gives. */
function row(entry, parent, when, selected) {
  const kind = entry.kind
  const value = entry[kind] || ""
  const lines = [`item=${entry.item}`, `title=${entry.title}`, `detail=${when(entry)} · ${entry.detail || entry.what}`, `icon=${entry.look}`]
  if (parent) lines.splice(1, 0, `parent=${parent}`)
  if (kind === "url" || kind === "text") lines.push(`${kind}=${value}`, `keywords=${value.slice(0, 200)}`)
  if (kind === "text" && entry["text.file"]) lines.push(`text.file=${entry["text.file"]}`, `file=${entry["text.file"]}`)
  if (entry.app) lines.push(`app=${entry.app}`)
  if (kind === "file") lines.push(`file=${value}`, `data.file=${value}`)
  if (selected) lines.push("selected=true")
  lines.push("", "button=press", `parent=${entry.item}`, "title=Copy")
  return lines.join("\n")
}

/** The weekday and time of an entry, such as `Tue 10:12`. */
function weekdayTime(entry) {
  const [year, month, date] = (entry.at || "").slice(0, 10).split("-").map(Number)
  return `${weekdays[new Date(year, month - 1, date).getDay()]} ${time(entry)}`
}

/** The row whose Return opens what is older in the Timeline. */
const older = ["item=older", "parent=list", "title=Older in Timeline", "detail=In the Timeline window", "icon=clock.arrow.circlepath", "action=timeline open --spot clipboard", "hides=press", "hides=paste", "hides=forget", "", "button=press", "parent=older", "title=Open"].join("\n")

/** The row of an empty list: what to do. */
function empty(text, keep) {
  if (keep === "Never") return "item=empty\ntitle=Clipboard keeps nothing.\ndetail=Set Keep history in its Settings.\nicon=doc.on.clipboard\nhides=press\nhides=paste\nhides=forget"
  if (text.trim()) return `item=empty\ntitle=Nothing you copied matches “${text.trim()}”.\nicon=magnifyingglass\nhides=press\nhides=paste\nhides=forget`
  return "item=empty\ntitle=Copy something, and it shows here.\nicon=doc.on.clipboard\nhides=press\nhides=paste\nhides=forget"
}

/** The frame of your nine newest copies, or of the nine that best match the text, with the Timeline row last. */
async function list(env, text) {
  const found = entries(await env.timeline.list({ limit: String(limit), search: text.trim() ? text : undefined }))
  const blocks = ["frame=\ntitle=Clipboard", "button=press\ntitle=Copy\nscope=item", "button=paste\ntitle=Paste\nshortcut=cmd+return\nscope=item", "button=forget\ntitle=Forget\nshortcut=cmd+backspace\nscope=item\nclose=false", "box=list\nrole=list\nrecents=false\nhotkeys=true\npeek=true"]
  if (!found.length) return [...blocks, empty(text, env.settings.keep)].join("\n\n") + "\n"
  found.forEach((entry, index) => blocks.push(row(entry, "list", weekdayTime, !text.trim() && index === 1), ...entry.peek))
  blocks.push(older)
  return blocks.join("\n\n") + "\n"
}

/** The frame of a locked timeline: one row whose Return unlocks it with Touch ID, after which the sheet shows again. */
function locked(title) {
  return [`frame=\ntitle=${title}`, "box=list\nrole=list\nrecents=false", "item=locked\nparent=list\ntitle=Your Timeline is locked.\ndetail=Unlock it with Touch ID to see what you copied.\nicon=lock.fill\naction=timeline unlock\nhides=press\nhides=paste\nhides=forget", "button=press\nparent=locked\ntitle=Unlock"].join("\n\n") + "\n"
}

/** What the work returns, or the locked frame when the timeline is locked. */
async function unlessLocked(work, title) {
  try {
    return await work()
  } catch (error) {
    if (/locked/.test(String(error && error.message))) return locked(title)
    throw error
  }
}

/** Whether a press names a copy, not the empty row or the Timeline row. */
function isCopy(item) {
  return Boolean(item) && item !== "empty" && item !== "older" && item !== "locked"
}

/** Copies the entry of a row: its file as Finder does, or the whole text or link that `timeline get` prints. */
async function copy(input, env) {
  if (input["openspot.item.data.file"]) return env.clipboard.copy(input["openspot.item.data.file"])
  await env.clipboard.copy(undefined, { stdin: await env.timeline.get(input["openspot.item"], { bytes: true }) })
}

export default {
  "openspot.clipboard.change"(_, env) {
    return keep(env)
  },
  async show(input, env) {
    if (input["openspot.event"] === "openspot.panel.open") return env.attachment.addClipboard({ within: "2m" }).then(() => "")
    return unlessLocked(() => list(env, ""), "Clipboard")
  },
  "openspot.sheet.text"(input, env) {
    return unlessLocked(() => list(env, input["openspot.value"] || ""), "Clipboard")
  },
  async search({ "openspot.query": text }, env) {
    if (String(env.settings["in-search"]) !== "true" || !String(text || "").trim()) return ""
    const found = entries(await env.timeline.list({ search: text, limit: String(shown) }).catch(() => ""))
    return found.map((entry) => row(entry, "", (one) => `Clipboard · ${weekdayTime(one)}`, false)).join("\n\n") + (found.length ? "\n" : "")
  },
  async press(input, env) {
    if (!isCopy(input["openspot.item"])) return
    await copy(input, env)
    await env.notify("Copied.")
  },
  async paste(input, env) {
    if (!isCopy(input["openspot.item"])) return
    if (input["openspot.item.data.file"]) return env.clipboard.paste(input["openspot.item.data.file"])
    await env.clipboard.paste(undefined, { text: await env.timeline.get(input["openspot.item"]) })
  },
  async forget({ "openspot.item": item }, env) {
    if (!isCopy(item)) return
    await env.timeline.forget(item)
    await env.cache.set("forgotten", item)
    await env.notify("Forgot it. Click to put it back.", { id: "forgot", action: "restore" })
  },
  async restore(_, env) {
    const item = (await env.cache.get("forgotten"))?.value
    await env.cache.set("forgotten", "")
    await env.notify.remove("forgot")
    if (item) await env.timeline.restore(item)
  },
}
