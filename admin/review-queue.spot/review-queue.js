/** The releases that wait for an admin of the Store. Each one asks on the Alerts card, with a link to its page, and
 * `alerts.answered` brings the answer: Approve signs it, and Reject opens the page that asks for the reason. An ask is
 * added when the panel opens or a release is proposed, so one that Openspot lost, or whose approval failed, comes back
 * then. The sheet lists the same releases, and each spot of the Store, which Remove takes out. */

/** The start of the id of each ask, which tells it from the alerts of others. */
const askPrefix = "review."

/** The start of the route of the page that asks why a release is rejected, before the id of its ask. */
const rejectRoute = "reject-"

/** How long an ask waits, the longest that Alerts takes. */
const askTime = "24h"

/** The cache key of the releases this spot judged, so each row keeps its place with a mark until the next open. */
const judgedKey = "judged"

/** The events at which each waiting release asks. */
const asking = ["openspot.panel.open", "openspot.store.proposal"]

/** The events that clear the marks. */
const openings = ["openspot.panel.open", "openspot.sheet.open"]

/** The icon and the colour of each verdict. */
const marks = {
  approved: { icon: "checkmark.circle", color: "good" },
  rejected: { icon: "xmark.circle", color: "bad" },
}

/** The releases whose verdict is being signed, which don't ask again meanwhile. */
const judging = new Set()

/** The list that a command printed as JSON. */
function listOf(text) {
  return text ? JSON.parse(text) : []
}

/** The proposed releases, as the Store's relay gives them. */
async function proposed(env) {
  return listOf(await env.store.proposed({ json: true }))
}

/** The releases this spot judged since the last open, each with its verdict. */
async function judged(env) {
  return listOf((await env.cache.get(judgedKey))?.value)
}

/** The id of the ask of a release: an id of Alerts holds 64 characters, so it takes the start of the event's. */
function askID(release) {
  return askPrefix + release.event.slice(0, 40)
}

/** A release in words, such as `Cups 3`. */
function nameOf(release) {
  return `${release.title} ${release.version}`
}

/** When a release was proposed, who made it, and whether it has tests. */
function detailOf(release) {
  const seconds = Math.max(0, Math.floor(Date.now() / 1000) - release.created)
  const ago = seconds < 3600 ? `${Math.floor(seconds / 60)} min ago` : seconds < 86400 ? `${Math.floor(seconds / 3600)} h ago` : `${Math.floor(seconds / 86400)} d ago`
  return [ago, release.author, release.tests ? "Tests" : "No tests"].join(" · ")
}

/** Asks for each release that has no ask, and takes away each ask whose release no longer waits. */
async function ask(releases, env) {
  const listed = await env.alerts.list()
  const asked = [].concat(listed?.id ?? []).filter((id) => id.startsWith(askPrefix))
  const waiting = releases.filter((release) => !judging.has(release.event))
  for (const id of asked) if (!releases.some((release) => askID(release) === id)) await env.alerts.remove({ id }).catch(() => {})
  for (const release of waiting) {
    if (asked.includes(askID(release))) continue
    env.alerts.add({
      id: askID(release), title: `Approve ${nameOf(release)}?`, detail: [release.author, release.tests ? "Tests" : "No tests"].join(" · "),
      icon: "shippingbox", from: "Store", approve: "Approve", reject: "Reject", link: `openspot://store/${release.event}`, timeout: askTime,
    }).catch(() => {})
  }
}

/** Signs the verdict on a release, marks its row and takes its ask away. */
async function judge(event, verdict, env, reason) {
  const release = (await proposed(env)).find((one) => one.event === event)
  judging.add(event)
  try {
    if (verdict === "approved") await env.store.approve(event)
    else await env.store.reject(event, reason)
  } finally {
    judging.delete(event)
  }
  if (!release) return
  await env.cache.set(judgedKey, JSON.stringify([...(await judged(env)), { ...release, verdict }]))
  await env.alerts.remove({ id: askID(release) }).catch(() => {})
}

/** The form that asks for the reason of an action. */
function reasonForm(action, title) {
  return [
    { form: action, title },
    { field: "reason", title: "Reason", placeholder: "Why, for the author", required: "true" },
  ]
}

/** The release that the route of the reject page names, or none when it no longer waits. */
async function routed(route, env) {
  return (await proposed(env)).find((release) => rejectRoute + askID(release) === route)
}

/** The count on the card and in the menu bar, and the list of the releases and the spots of the Store. */
async function frame(input, env) {
  const event = input["openspot.event"]
  if (openings.includes(event) && (await judged(env)).length) await env.cache.set(judgedKey, "")
  const releases = await proposed(env)
  if (asking.includes(event)) await ask(releases, env).catch(() => {})
  const store = await env.store.list({ json: true }).then(listOf).catch(() => [])
  const marked = (await judged(env)).filter((one) => !releases.some((release) => release.event === one.event))
  const rows = [...releases, ...marked].sort((a, b) => b.created - a.created)
  return [
    { frame: "", detail: releases.length ? `${releases.length} waiting` : "Nothing waiting", class: "gap-inner" },
    { number: "count", value: String(releases.length), title: "Waiting", class: "menubar:flex" },
    { box: "items", role: "list" },
    { button: "approve", parent: "items", title: "Approve", shortcut: "cmd+return" },
    { button: "reject", parent: "items", title: "Reject", shortcut: "cmd+backspace" },
    { button: "reveal", parent: "items", title: "Show in Finder", shortcut: "cmd+shift+r" },
    { button: "remove", parent: "items", title: "Remove from Store" },
    ...rows.map((release) => ({ item: release.event, parent: "items", title: nameOf(release), detail: detailOf(release), icon: "shippingbox", ...marks[release.verdict], hides: "remove" })),
    ...store.filter((spot) => spot.store).map((spot) => ({ item: spot.item, parent: "items", title: spot.title, detail: "In the Store", icon: "bag", hides: ["approve", "reject", "reveal"] })),
  ]
}

export default {
  async show(input, env) {
    const route = input["openspot.route"] || ""
    const release = route ? await routed(route, env) : undefined
    return release ? reasonForm("reject", `Reject ${nameOf(release)}`) : frame(input, env)
  },
  async "openspot.store.proposal"(input, env) {
    return frame({ ...input, "openspot.event": "openspot.store.proposal" }, env)
  },
  async "alerts.answered"({ id, button, status }, env) {
    if (status !== "answered" || !id.startsWith(askPrefix)) return
    const release = (await proposed(env)).find((one) => askID(one) === id)
    if (!release) return
    if (button === "approve") await judge(release.event, "approved", env)
    else await env.spot.push("review-queue", rejectRoute + id)
  },
  async press(input, env) {
    await env.store.open(input["openspot.item"])
  },
  async approve(input, env) {
    await judge(input["openspot.item"], "approved", env)
  },
  async reject(input, env) {
    if (!input.reason) return reasonForm("reject", "Reject")
    const route = input["openspot.route"] || ""
    if (!route) return judge(input["openspot.item"], "rejected", env, input.reason)
    const release = await routed(route, env)
    if (!release) throw new Error("This release no longer waits.")
    await judge(release.event, "rejected", env, input.reason)
    await env.route.back()
  },
  async remove(input, env) {
    if (!input.reason) return reasonForm("remove", "Remove from Store")
    await env.store.remove(input["openspot.item"], input.reason)
  },
  async reveal(input, env) {
    await env.file.open(await env.store.open(input["openspot.item"]))
  },
}
