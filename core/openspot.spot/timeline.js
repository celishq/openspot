/** The timeline of every spot, newest first, under a heading for each day, a page of 60 entries at a time: the newest
 * ones, or the best that hold each word typed in the sheet, as Openspot's search ranks them. With no word but `spot:`
 * or `is:`, the last six hours show one entry a row, and the older past a row for each part of today, day and week, whose peek
 * lists its newest entries and whose Return opens them on a page with its `on:` word. The words `spot:<id>`,
 * `since:<age>`, `is:session`, `tag:<word>` or `-tag:<word>`, `on:<span>` and `sort:newest` or `sort:oldest` in the sheet keep the entries of a spot, an age, a kind, a tag or a span, and list them by
 * time. While the last word is a filter word being typed, Filters lists what it can become, and Return types one.
 * Sessions list only under `is:session`. Return copies an entry, or opens again a session that Openspot kept, ⌘Return pastes it into the front app, ⌘⌫ forgets it, with a toast that puts it back, and Tab hands it to a spot that takes it. A row
 * holds at most the start of a long text, so a copy pipes the whole value that `timeline get` prints into
 * `clipboard copy`. With Show in search on, the panel's search lists the first three rows that the sheet shows for the
 * words. */

const limit = 60
const recent = "6h"
const shownGroup = 3
const shownWords = 6
const pinTag = "pinned"
const weekdays = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
const months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]

/** The entries that `openspot timeline list` printed, each as its keys with their values still escaped, its files, and
 * the blocks of its kept peek, which follow it as they are. */
function entries(text) {
  return groups(text).flatMap((group) => group.entries)
}

/** The groups that `openspot timeline list --fold` printed, each as its keys and lines and the entries under it; the
 * entries before the first group sit in one group with no keys. */
function groups(text) {
  const found = [{ entries: [] }]
  for (const block of text.split("\n\n").filter((block) => block.trim() !== "")) {
    const last = found[found.length - 1]
    if (block.startsWith("group=")) {
      found.push({ ...keysOf(block), entries: [] })
    } else if (block.startsWith("item=")) {
      last.entries.push(entry(block))
    } else if (last.entries.length) {
      last.entries[last.entries.length - 1].peek.push(block)
    }
  }
  return found.filter((group) => group.group || group.entries.length)
}

/** The keys of a block, with each line of a key that repeats, such as `spot`, in a list. */
function keysOf(block) {
  const keys = { spot: [], icon: [] }
  for (const line of block.split("\n")) {
    const at = line.indexOf("=")
    if (at <= 0) continue
    const key = line.slice(0, at)
    if (Array.isArray(keys[key])) keys[key].push(line.slice(at + 1))
    else if (!(key in keys)) keys[key] = line.slice(at + 1)
  }
  return keys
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

/** The words of what an entry holds, such as `github.com`, `3 lines` or `Image`. */
function what(entry) {
  const value = entry[entry.kind] || ""
  if (entry.kind === "url") return value.replace(/^[a-zA-Z]+:\/\//, "").replace(/[/?#].*/, "")
  if (entry.kind === "file") {
    if (entry.files.length > 1) return `${entry.files.length} files`
    return { image: "Image", video: "Video" }[entry.type] || "File"
  }
  if (entry["text.file"]) return "Long text"
  const lines = (value.match(/\\n/g) || []).length + 1
  return lines > 1 ? `${lines} lines` : `${value.length} characters`
}

/** The name of a spot, from its id, such as Notes from `notes` or `me/notes`. */
function source(spot) {
  const name = spot.replace(/.*\//, "")
  return name.charAt(0).toUpperCase() + name.slice(1)
}

/** The lines of the row of a session that Openspot kept, whose Return opens the place again. */
function session(entry, parent, when) {
  return [`item=${entry.item}`, `parent=${parent}`, `title=${entry.title}`, `detail=${when(entry)} · Session`, `icon=${entry.icon || "clock"}`, `action=session open ${entry.session}`, "hides=paste", "hides=pin", "hides=unpin", "", "button=press", `parent=${entry.item}`, "title=Open"].join("\n")
}

/** The time of an entry, such as `10:12`. */
function time(entry) {
  return (entry.at || "").slice(11, 16)
}

/** The weekday and time of an entry, such as `Tue 10:12`. */
function weekdayTime(entry) {
  const [year, month, date] = (entry.at || "").slice(0, 10).split("-").map(Number)
  return `${weekdays[new Date(year, month - 1, date).getDay()].slice(0, 3)} ${time(entry)}`
}

/** The date of an entry, such as `Nov 17`. */
function shortDate(entry) {
  const [, month, date] = (entry.at || "").slice(0, 10).split("-").map(Number)
  return `${months[month - 1].slice(0, 3)} ${date}`
}

/** The lines of one row. */
function row(entry, parent, when) {
  const kind = entry.kind
  const value = entry[kind] || ""
  let detail = `${when(entry)} · ${entry.detail || what(entry)}`
  if (entry.spot !== "clipboard") detail += ` · ${source(entry.spot)}`
  const color = /^#([0-9a-fA-F]{3}|[0-9a-fA-F]{6})$/.test(value) ? value.toLowerCase() : ""
  const picture = (entry.type === "image" || entry.type === "video") && entry.files.length === 1 ? value : ""
  const icon = color || picture || entry.icon || (kind === "url" ? "link" : kind === "file" ? "doc" : "textformat")
  const lines = [`item=${entry.item}`, `parent=${parent}`, `title=${entry.title}`, `detail=${detail}`, `icon=${icon}`]
  if (kind === "url" || kind === "text") lines.push(`${kind}=${value}`)
  if (kind === "text" && entry["text.file"]) lines.push(`text.file=${entry["text.file"]}`, `file=${entry["text.file"]}`)
  if (entry.app) lines.push(`app=${entry.app}`)
  if (kind === "text" || kind === "url") lines.push(`keywords=${value.slice(0, 200)}`)
  if (kind === "file") lines.push(`file=${value}`, `data.file=${value}`)
  lines.push(entry.tags.includes(pinTag) ? "hides=pin" : "hides=unpin")
  lines.push("", "button=press", `parent=${entry.item}`, "title=Copy")
  return lines.join("\n")
}

/** The title of a group: its part of the day, such as `Morning`, its day, or its week, such as `Last week` or
 * `Week of November 16`. */
function groupTitle(group, now) {
  const at = group.at || ""
  const [year, month, date] = at.slice(0, 10).split("-").map(Number)
  if (group.size === "part") {
    const part = group.group.replace(/.*-/, "")
    return part.charAt(0).toUpperCase() + part.slice(1)
  }
  if (group.size === "day") return dayTitle(at.slice(0, 10), now)
  const lastWeek = new Date(now.getFullYear(), now.getMonth(), now.getDate() - 7)
  const start = new Date(year, month - 1, date)
  return lastWeek >= start && lastWeek < new Date(year, month - 1, date + 7) ? "Last week" : `Week of ${months[month - 1]} ${date}`
}

/** The line under a group's title: its copies, its sessions, the other spots and the apps it holds most. */
function groupDetail(group) {
  const parts = []
  const counts = group.spot.map((line) => ({ spot: line.slice(0, line.lastIndexOf(":")), count: Number(line.slice(line.lastIndexOf(":") + 1)) }))
  const copies = counts.find((count) => count.spot === "clipboard")?.count || 0
  const sessions = Number(group.sessions || 0)
  if (copies) parts.push(`${copies} ${copies === 1 ? "copy" : "copies"}`)
  if (sessions) parts.push(`${sessions} ${sessions === 1 ? "session" : "sessions"}`)
  for (const count of counts.filter((count) => count.spot !== "clipboard" && count.spot !== "openspot").slice(0, 2)) {
    parts.push(`${count.count} from ${source(count.spot)}`)
  }
  const apps = group.icon.filter((icon) => icon.endsWith(".app")).map((icon) => icon.replace(/.*\//, "").replace(/\.app$/, ""))
  if (apps.length) parts.push(apps.join(", "))
  return parts.join(" · ")
}

/** The lines of a group's row, whose Return lists its entries on a page of their own, and of its peek, which lists its
 * newest entries. */
function summary(group, parent, now) {
  const id = `group-${group.group}`
  const title = groupTitle(group, now)
  const icon = group.icon.find((icon) => icon.endsWith(".app")) || "square.stack"
  const head = [`item=${id}`, `parent=${parent}`, `title=${title}`, `detail=${groupDetail(group)}`, `icon=${icon}`, `action=route push span --title ${JSON.stringify(title)} --query ${JSON.stringify(`on:${group.group} `)}`, "hides=press", "hides=paste", "hides=forget", "hides=pin", "hides=unpin", "", "button=press", `parent=${id}`, "title=Show"].join("\n")
  const when = group.size === "week" ? weekdayTime : time
  const shown = group.entries.map((entry, index) => `text=${id}-${index}\nparent=${id}-peek\nvalue=${when(entry)}  ${entry.title}`)
  const more = Number(group.count) - group.entries.length
  if (more > 0) shown.push(`text=${id}-more\nparent=${id}-peek\nvalue=and ${more} more`)
  return [head, `box=${id}-peek\nrole=peek\nparent=${id}\nclass=flex-col gap-inner`, `text=${id}-head\nparent=${id}-peek\nvalue=${title} · ${group.count} entries\nclass=font-title`, ...shown]
}

/** The frame of the entries that `timeline list` finds for the text, its words and its filter words, or the newest
 * ones, after the entry of `after` for a next page. When the words only pick a spot or a kind, the list folds: the
 * entries of the last six hours show one by one, and the older ones in a row for each part of today, day and week. */
function list(text, count, after, settings) {
  const search = text.trim() ? ["--search", text] : []
  const next = after ? ["--after", after] : []
  const listed = groups(run(["timeline", "list", "--all", "--limit", String(count || limit), "--fold", recent, "--parts", parts(settings), ...search, ...next]))
  const now = new Date()
  const found = listed.filter((group) => !group.group).flatMap((group) => group.entries)
  const older = listed.filter((group) => group.group)
  const blocks = ["frame="]
  const boxes = new Set()
  const words = suggestions(text)
  const box = (id, title) => {
    if (blocks.length === 1) {
      blocks[0] += "\ntitle=Timeline"
      blocks.push("button=press\ntitle=Copy\nscope=item")
      blocks.push("button=paste\ntitle=Paste\nshortcut=cmd+return\nscope=item")
      blocks.push("button=forget\ntitle=Forget\nshortcut=cmd+backspace\nscope=item\nclose=false")
      blocks.push("button=pin\ntitle=Pin\nscope=item\nclose=false")
      blocks.push("button=unpin\ntitle=Unpin\nscope=item\nclose=false")
      blocks.push("box=list\nrole=list\nrecents=false\nhotkeys=true")
    }
    if (!boxes.has(id)) blocks.push(`text=${id}-head\nparent=list\nclass=font-section\nvalue=${title}`, `box=${id}\nparent=list`)
    boxes.add(id)
    return id
  }
  if (words.length && !after) {
    box("words", "Filters")
    blocks.push(...words)
  }
  const place = (entry, parent, when) => blocks.push(entry.session ? session(entry, parent, when) : row(entry, parent, when), ...entry.peek)
  const pinned = text.trim() || after ? [] : entries(run(["timeline", "list", "--all", "--search", `tag:${pinTag} `, "--limit", String(limit)]))
  const pins = new Set(pinned.map((entry) => entry.item))
  for (const entry of pinned) place(entry, box("pinned", "Pinned"), weekdayTime)
  for (const entry of found.filter((entry) => !pins.has(entry.item))) {
    const day = (entry.at || "").slice(0, 10)
    place(entry, box(`day-${day}`, dayTitle(day, now)), time)
  }
  for (const group of older) {
    const parent = group.size === "part" ? box(`day-${dayOf(now)}`, "Today") : group.size === "day" ? box("week", "This Week") : box("earlier", "Earlier")
    const when = group.size === "part" ? time : group.size === "day" ? weekdayTime : shortDate
    if (Number(group.count) <= shownGroup) group.entries.filter((entry) => !pins.has(entry.item)).forEach((entry) => place(entry, parent, when))
    else blocks.push(...summary(group, parent, now))
  }
  if (!boxes.size && after) return ""
  if (!boxes.size) {
    const words = text.trim().split(/\s+/).filter((word) => word !== "")
    const copies = words.length === 1 && words[0] === "spot:clipboard"
    blocks.push(text.trim() && !copies ? `item=empty\ntitle=Nothing in the timeline matches “${text.trim()}”.\nicon=magnifyingglass\nhides=press\nhides=paste\nhides=forget` : "item=empty\ntitle=Copy something, and it shows here.\nicon=doc.on.clipboard\nhides=press\nhides=paste\nhides=forget")
  }
  return blocks.join("\n\n") + "\n"
}

/** The values that a filter word can take, each with the line under it: the spots and tags of the newest entries,
 * and the fixed words of the others. */
function values(key) {
  const day = (offset) => {
    const now = new Date()
    return dayOf(new Date(now.getFullYear(), now.getMonth(), now.getDate() - offset))
  }
  const fixed = {
    is: [["session", "Your sessions"]],
    since: [["today", "Since midnight"], ["1h", "The last hour"], ["1d", "The last day"], ["7d", "The last week"]],
    sort: [["newest", "Newest first"], ["oldest", "Oldest first"]],
    on: [[day(0), "Today"], [day(1), "Yesterday"]],
  }
  if (fixed[key]) return fixed[key]
  if (!["spot", "tag", "-tag"].includes(key)) return []
  const kept = entries(run(["timeline", "list", "--all", "--limit", String(limit * 5)]))
  const found = key === "spot" ? kept.map((entry) => entry.spot) : kept.flatMap((entry) => entry.tags)
  return [...new Set(found)].filter(Boolean).sort().map((value) => [value, key === "spot" ? source(value) : key === "tag" ? "Keeps this tag" : "Leaves this tag out"])
}

/** The rows of the words that the last word could become while a filter word is typed, whose Return types it. */
function suggestions(text) {
  if (text === "" || /\s$/.test(text)) return []
  const words = text.split(/\s+/)
  const last = words.pop()
  const at = last.indexOf(":")
  if (at <= 0) return []
  const key = last.slice(0, at).toLowerCase()
  const typed = last.slice(at + 1).toLowerCase()
  const before = words.length ? `${words.join(" ")} ` : ""
  return values(key)
    .filter(([value]) => value.toLowerCase().startsWith(typed) && value.toLowerCase() !== typed)
    .slice(0, shownWords)
    .map(([value, detail]) => [`item=word-${key}:${value}`, "parent=words", `title=${key}:${value}`, `detail=${detail}`, "icon=line.3.horizontal.decrease", `action=panel type ${JSON.stringify(`${before}${key}:${value} `)} --clear`, "hides=press", "hides=paste", "hides=forget", "hides=pin", "hides=unpin", "", "button=press", `parent=word-${key}:${value}`, "title=Type"].join("\n"))
}

/** The hours at which the morning, the afternoon and the evening start, from Settings, as `--parts` takes them. */
function parts(settings) {
  const hour = (value, fallback) => Number(String(value ?? "").split(":")[0]) || fallback
  return [hour(settings?.morning, 5), hour(settings?.afternoon, 12), hour(settings?.evening, 17)].join(",")
}

/** Runs an `openspot` command, and fails with what it said when it fails. */
function run(words) {
  const ran = openspot.call(words)
  if (ran.code !== 0) throw new Error((ran.stderr || ran.stdout || "").trim() || `Timeline could not run ${words.join(" ")}.`)
  return ran.stdout
}

/** The rows of the panel's search: the first three entries that the sheet lists for the words, each with its Copy. */
function found(text, settings) {
  const rows = list(text, 3, "", settings).split("\n\n").map((block) => keysOf(block))
  const kept = new Set(rows.filter((row) => row.item && row.item !== "empty" && !row.item.startsWith("group-") && !row.item.startsWith("word-")).map((row) => row.item))
  return rows.filter((row) => kept.has(row.item) || (row.button === "press" && kept.has(row.parent))).map(({ spot, icon, parent, ...row }) => {
    const found = Object.fromEntries(Object.entries({ ...row, ...(icon.length ? { icon: icon[0] } : {}) }).map(([key, value]) => [key, value.replace(/\\(\\|n)/g, (_, c) => (c === "n" ? "\n" : "\\"))]))
    if (row.item) found.detail = `Timeline · ${row.detail}`
    else found.parent = parent
    return found
  })
}

/** Copies the entry of a row: its file as Finder does, or the whole text or link that `timeline get` prints. */
function copy(input) {
  if (input["openspot.item.data.file"]) return run(["clipboard", "copy", input["openspot.item.data.file"]])
  const copied = openspot.call(["clipboard", "copy"], run(["timeline", "get", input["openspot.item"]]))
  if (copied.code !== 0) throw new Error((copied.stderr || copied.stdout || "").trim() || "Timeline could not copy that entry.")
}

export default {
  show(_, env) {
    const days = String(env.settings.keep ?? "").replace(/[^0-9]/g, "")
    if (days) run(["timeline", "keep", days])
    return list("", limit, "", env.settings)
  },
  "openspot.sheet.text"(input, env) {
    return list(input["openspot.value"] || "", input.limit, "", env.settings)
  },
  "openspot.sheet.more"(input, env) {
    return list(input["openspot.value"] || "", limit, input["openspot.after"], env.settings)
  },
  search({ "openspot.query": text }, env) {
    return String(env.settings["in-search"]) === "true" ? found(text || "", env.settings) : []
  },
  command() {
    run(["spot", "open", "openspot/timeline"])
  },
  sessions() {
    run(["spot", "open", "openspot/timeline", "--query", "is:session "])
  },
  press(input) {
    if (!input["openspot.item"] || input["openspot.item"] === "empty" || input["openspot.item"].startsWith("group-")) return
    copy(input)
    run(["notify", "Copied."])
  },
  paste(input) {
    if (!input["openspot.item"] || input["openspot.item"] === "empty" || input["openspot.item"].startsWith("group-")) return
    if (input["openspot.item.data.file"]) return run(["clipboard", "paste", input["openspot.item.data.file"]])
    run(["clipboard", "paste", "--text", run(["timeline", "get", input["openspot.item"]])])
  },
  forget({ "openspot.item": item }, env) {
    run(["timeline", "forget", item])
    env.cache.set("forgotten", item)
    run(["notify", "--id", "forgot", "--action", "restore", "Forgot it. Click to put it back."])
  },
  restore(input, env) {
    const item = env.cache.get("forgotten")?.value
    env.cache.set("forgotten", "")
    run(["notify", "--remove", "forgot"])
    if (item) run(["timeline", "restore", item])
  },
  pin({ "openspot.item": item }) {
    run(["timeline", "tag", item, pinTag])
  },
  unpin({ "openspot.item": item }) {
    run(["timeline", "untag", item, pinTag])
  },
  pause() {
    run(["timeline", "pause", "1h"])
    run(["notify", "Timeline keeps nothing for an hour."])
  },
  resume() {
    run(["timeline", "resume"])
    run(["notify", "Timeline keeps what you copy again."])
  },
}
