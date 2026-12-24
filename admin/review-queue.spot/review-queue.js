/** The releases that wait for an admin of the Store. Each one asks on the Alerts card: Open shows its page in the
 * Store, and Later keeps it off the card until Openspot starts again. An ask is added when the panel opens or a release
 * is proposed, so one you opened and didn't judge comes back at the next open. The sheet lists the same releases, which
 * it approves and rejects, and each spot of the Store, which Remove takes out. */

/** How long an ask waits, the longest that Alerts takes. */
const askTime = "24h"

/** The cache key of the releases that the relay gave last, so a press waits on no read. One you judged has its `verdict`,
 * and keeps its place with a mark until the next open. */
const releasesKey = "releases"

/** The cache key of the ids of the releases you put off since Openspot started. */
const laterKey = "later"

/** The events that read the releases again and clear the marks. */
const openings = ["openspot.panel.open", "openspot.sheet.open"]

/** The icon and the colour of each verdict. */
const marks = {
  approved: { icon: "checkmark.circle", color: "good" },
  rejected: { icon: "xmark.circle", color: "bad" },
}

/** The list that a command printed as JSON. */
function listOf(text) {
  return text ? JSON.parse(text) : []
}

/** A list kept in the cache. */
async function kept(key, env) {
  return listOf((await env.cache.get(key))?.value)
}

/** The releases that the Store's relay gives now, beside the marked ones, which stay. */
async function read(env, marked = []) {
  const proposed = listOf(await env.store.proposed({ json: true }))
  const releases = [...proposed.filter((release) => !marked.some((one) => one.event === release.event)), ...marked]
  await env.cache.set(releasesKey, JSON.stringify(releases))
  return releases
}

/** Whether a release waits for a verdict. */
function isWaiting(release) {
  return !release.verdict
}

/** Whether an alert is an ask of this spot, whose id is the id of its release. */
function isRelease(id) {
  return /^[0-9a-f]{64}$/.test(id)
}

/** A release in words, such as `Cups 3`. */
function nameOf(release) {
  return `${release.title} ${release.version}`
}

/** Who made a release, and whether it has tests. */
function originOf(release) {
  return `${release.author} · ${release.tests ? "Tests" : "No tests"}`
}

/** When a release was proposed, such as `5 min ago`. */
function ageOf(release) {
  const seconds = Math.max(0, Math.floor(Date.now() / 1000) - release.created)
  return seconds < 3600 ? `${Math.floor(seconds / 60)} min ago` : seconds < 86400 ? `${Math.floor(seconds / 3600)} h ago` : `${Math.floor(seconds / 86400)} d ago`
}

/** Makes the asks match the releases that wait: adds each one that is missing and not put off, and removes each one
 * whose release no longer waits. */
async function syncAsks(releases, env) {
  const asked = [].concat((await env.alerts.list())?.id ?? []).filter(isRelease)
  const settled = [...asked, ...(await kept(laterKey, env))]
  for (const id of asked) if (!releases.some((release) => release.event === id)) await env.alerts.remove({ id }).catch(() => {})
  for (const release of releases) {
    if (settled.includes(release.event)) continue
    env.alerts.add({
      id: release.event, title: `Review ${nameOf(release)}?`, detail: originOf(release),
      icon: "shippingbox", from: "Store", approve: "Open", reject: "Later", timeout: askTime,
    }).catch(() => {})
  }
}

/** Signs the verdict on a release, takes its ask away and gives the list with its row marked. */
async function judge(event, verdict, env, reason) {
  if (verdict === "approved") await env.store.approve(event)
  else await env.store.reject(event, reason)
  const releases = (await kept(releasesKey, env)).map((release) => (release.event === event ? { ...release, verdict } : release))
  await env.cache.set(releasesKey, JSON.stringify(releases))
  await env.alerts.remove({ id: event }).catch(() => {})
  return frame(releases, env)
}

/** The form that asks for the reason of an action, and what it says while the action runs. */
function reasonForm(action, title, wait) {
  return [
    { form: action, title, wait },
    { field: "reason", title: "Reason", placeholder: "Why, for the author", required: "true" },
  ]
}

/** The count on the card and in the menu bar, and the list of the releases and the spots of the Store. */
async function frame(releases, env) {
  const waiting = releases.filter(isWaiting).length
  const store = await env.store.list({ json: true }).then(listOf).catch(() => [])
  const rows = [...releases].sort((a, b) => b.created - a.created)
  return [
    { frame: "", detail: waiting ? `${waiting} waiting` : "Nothing waiting", class: "gap-inner" },
    { number: "count", value: String(waiting), title: "Waiting", class: "menubar:flex" },
    { box: "items", role: "list" },
    { button: "approve", parent: "items", title: "Approve", shortcut: "cmd+return", wait: "Approving", close: "false" },
    { button: "reject", parent: "items", title: "Reject", shortcut: "cmd+backspace", close: "false" },
    { button: "reveal", parent: "items", title: "Show in Finder", shortcut: "cmd+shift+r", close: "false" },
    { button: "remove", parent: "items", title: "Remove from Store", close: "false" },
    ...rows.map((release) => ({ item: release.event, parent: "items", title: nameOf(release), detail: `${ageOf(release)} · ${originOf(release)}`, icon: "shippingbox", ...marks[release.verdict], hides: "remove", close: "false" })),
    ...store.filter((spot) => spot.store).map((spot) => ({ item: spot.id, parent: "items", title: spot.name, detail: "In the Store", icon: "bag", hides: ["approve", "reject", "reveal"], close: "false" })),
  ]
}

export default {
  async show(input, env) {
    const event = input["openspot.event"]
    const last = openings.includes(event) ? null : (await env.cache.get(releasesKey))?.value
    const releases = last ? listOf(last) : await read(env)
    if (event === "openspot.panel.open") await syncAsks(releases, env).catch(() => {})
    return frame(releases, env)
  },
  async "openspot.app.launch"(input, env) {
    await env.cache.set(releasesKey, "")
    await env.cache.set(laterKey, "")
  },
  async "openspot.store.proposal"(input, env) {
    const releases = await read(env, (await kept(releasesKey, env)).filter((release) => !isWaiting(release)))
    await syncAsks(releases.filter(isWaiting), env).catch(() => {})
    return frame(releases, env)
  },
  async "alerts.answered"({ id, button }, env) {
    if (!isRelease(id)) return
    if (button === "approve") await env.store.open(id)
    if (button === "reject") await env.cache.set(laterKey, JSON.stringify([...(await kept(laterKey, env)), id]))
  },
  async press(input, env) {
    await env.store.open(input["openspot.item"])
  },
  async approve(input, env) {
    return judge(input["openspot.item"], "approved", env)
  },
  async reject(input, env) {
    if (!input.reason) return reasonForm("reject", "Reject", "Rejecting")
    return judge(input["openspot.item"], "rejected", env, input.reason)
  },
  async remove(input, env) {
    if (!input.reason) return reasonForm("remove", "Remove from Store", "Removing")
    await env.store.remove(input["openspot.item"], input.reason)
  },
  async reveal(input, env) {
    await env.open(await env.store.open(input["openspot.item"]))
  },
}
