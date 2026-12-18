/** What the Clipboard spot kept, newest first under a heading for each day, a page of 60 at a time, with the pinned
 * copies on top. The peek opens with the sheet, and the copy before your last one is selected, so Return puts it back
 * on the clipboard. Return copies a row, ⌘Return pastes it into the front app, ⌘1 to ⌘9 copy the first nine, ⌘⌫ forgets
 * one with a toast that puts it back, and the last row opens the older ones in the Timeline. With Show in search on,
 * the panel's search lists the three copies that match best. A row holds at most the start of a long text, so a copy
 * pipes the whole value that `timeline get` prints into `clipboard copy`. */

const limit = 60
const shown = 3
const pinTag = "pinned"
const weekdays = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
const months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]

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

/** The date of a day, such as `2026-11-26`, in the Mac's time zone. */
function dayOf(date) {
  const two = (number) => String(number).padStart(2, "0")
  return `${date.getFullYear()}-${two(date.getMonth() + 1)}-${two(date.getDate())}`
}

/** The heading of a day: Today, Yesterday, or its weekday and date. */
function dayTitle(day, now) {
  if (day === dayOf(now)) return "Today"
  if (day === dayOf(new Date(now.getFullYear(), now.getMonth(), now.getDate() - 1))) return "Yesterday"
  const [year, month, date] = day.split("-").map(Number)
  return `${weekdays[new Date(year, month - 1, date).getDay()]}, ${months[month - 1]} ${date}`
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
  lines.push(entry.tags.includes(pinTag) ? "hides=pin" : "hides=unpin")
  lines.push("", "button=press", `parent=${entry.item}`, "title=Copy")
  return lines.join("\n")
}

/** The weekday and time of an entry, such as `Tue 10:12`. */
function weekdayTime(entry) {
  const [year, month, date] = (entry.at || "").slice(0, 10).split("-").map(Number)
  return `${weekdays[new Date(year, month - 1, date).getDay()].slice(0, 3)} ${time(entry)}`
}

/** The row whose Return opens what is older in the Timeline. */
const older = ["item=older", "parent=list", "title=Older in Timeline", "detail=By day and by week", "icon=clock.arrow.circlepath", `action=spot open openspot/timeline --query ${JSON.stringify("spot:clipboard ")}`, "hides=press", "hides=paste", "hides=forget", "hides=pin", "hides=unpin", "", "button=press", "parent=older", "title=Open"].join("\n")

/** The row of an empty list: what to do, and where to keep history, which its Return opens. */
function empty(text) {
  if (text.trim()) return `item=empty\ntitle=Nothing you copied matches “${text.trim()}”.\nicon=magnifyingglass\nhides=press\nhides=paste\nhides=forget\nhides=pin\nhides=unpin`
  return ["item=empty", "title=Copy something, and it shows here.", "detail=Keep history must be on in the Settings of Clipboard.", "icon=doc.on.clipboard", "action=app settings --at spot/clipboard", "hides=paste", "hides=forget", "hides=pin", "hides=unpin", "", "button=press", "parent=empty", "title=Open Settings"].join("\n")
}

/** The frame of the copies that `timeline list` finds for the text, or the newest ones, after the entry of `after` for
 * a next page. */
async function list(env, text, count, after) {
  const size = Number(count) || limit
  const found = entries(await env.timeline.list({ spot: "clipboard", limit: String(size), search: text.trim() ? text : undefined, after: after || undefined }))
  const now = new Date()
  const first = !text.trim() && !after
  const pinned = first ? entries(await env.timeline.list({ spot: "clipboard", search: `tag:${pinTag} `, limit: String(limit) })) : []
  const pins = new Set(pinned.map((entry) => entry.item))
  const rest = found.filter((entry) => !pins.has(entry.item))
  const blocks = after ? [] : ["frame=\ntitle=Clipboard History", "button=press\ntitle=Copy\nscope=item", "button=paste\ntitle=Paste\nshortcut=cmd+return\nscope=item", "button=forget\ntitle=Forget\nshortcut=cmd+backspace\nscope=item\nclose=false", "button=pin\ntitle=Pin\nscope=item\nclose=false", "button=unpin\ntitle=Unpin\nscope=item\nclose=false", "box=list\nrole=list\nrecents=false\nhotkeys=true\npeek=true"]
  if (!pinned.length && !rest.length) return after ? "" : [...blocks, empty(text)].join("\n\n") + "\n"
  const boxes = new Set()
  const box = (id, title) => {
    if (!boxes.has(id)) blocks.push(`text=${id}-head\nparent=list\nclass=font-section\nvalue=${title}`, `box=${id}\nparent=list`)
    boxes.add(id)
    return id
  }
  for (const entry of pinned) blocks.push(row(entry, box("pinned", "Pinned"), weekdayTime, false), ...entry.peek)
  rest.forEach((entry, index) => {
    const day = (entry.at || "").slice(0, 10)
    blocks.push(row(entry, box(`day-${day}`, dayTitle(day, now)), time, first && index === 1), ...entry.peek)
  })
  if (found.length < size) blocks.push(older)
  return blocks.join("\n\n") + "\n"
}

/** Whether a press names a copy, not the empty row or the Timeline row. */
function isCopy(item) {
  return Boolean(item) && item !== "empty" && item !== "older"
}

/** Copies the entry of a row: its file as Finder does, or the whole text or link that `timeline get` prints. */
async function copy(input, env) {
  if (input["openspot.item.data.file"]) return env.clipboard.copy(input["openspot.item.data.file"])
  await env.clipboard.copy(undefined, { stdin: await env.timeline.get(input["openspot.item"], { bytes: true }) })
}

export default {
  show(_, env) {
    return list(env, "", limit, "")
  },
  "openspot.sheet.text"(input, env) {
    return list(env, input["openspot.value"] || "", input.limit, "")
  },
  "openspot.sheet.more"(input, env) {
    return list(env, input["openspot.value"] || "", limit, input["openspot.after"])
  },
  async search({ "openspot.query": text }, env) {
    if (String(env.settings["in-search"]) !== "true" || !String(text || "").trim()) return ""
    const found = entries(await env.timeline.list({ spot: "clipboard", search: text, limit: String(shown) }))
    return found.map((entry) => row(entry, "", (one) => `Clipboard History · ${weekdayTime(one)}`, false)).join("\n\n") + (found.length ? "\n" : "")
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
  async pin({ "openspot.item": item }, env) {
    if (isCopy(item)) await env.timeline.tag(item, pinTag)
  },
  async unpin({ "openspot.item": item }, env) {
    if (isCopy(item)) await env.timeline.untag(item, pinTag)
  },
}
