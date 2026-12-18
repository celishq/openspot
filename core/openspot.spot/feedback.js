const SENT = "Sent. Thank you for your feedback."

/** The draft: the message typed so far and the spot it is about. */
async function draft(env) {
  const kept = await env.cache.get("draft")
  return kept ? JSON.parse(kept.value) : { message: "", spot: "" }
}

/** Keeps the draft with each of `changes`. */
async function keep(env, changes) {
  await env.cache.set("draft", JSON.stringify({ ...(await draft(env)), ...changes }))
}

/** Your spots by the time you last used them, newest first, up to `count`, without the app's own. */
async function recent(env, count) {
  return (await env.spot.stats({ days: 7 }))
    .split("\n\n")
    .map((block) => Object.fromEntries(block.split("\n").map((line) => [line.slice(0, line.indexOf("=")), line.slice(line.indexOf("=") + 1)])))
    .filter((spot) => spot.item && spot.last && !spot.item.startsWith("openspot/"))
    .sort((a, b) => b.last.localeCompare(a.last))
    .slice(0, count)
}

/** The status of the app, as a function from a key to its value. */
async function status(env) {
  const text = await env.app.status()
  return (name) => text.match(new RegExp(`^${name}=(.*)$`, "m"))?.[1]
}

/** The app's version, the version of macOS and the model of the Mac, one a line. */
async function details(env) {
  const key = await status(env)
  return [`Openspot ${key("version") ?? "unknown"}`, `macOS ${key("macos") ?? "unknown"}`, key("model") ?? "unknown"]
}

/** The sheet: what it is about, the message, the contact, the switch of details, and the reason of a send that failed. */
async function page(env, { message, contact = "", include = true, reason = "" }) {
  const { spot } = await draft(env)
  const spots = await recent(env, 5)
  return [
    { frame: "", class: "gap-inner" },
    { field: "about", title: "About", type: "choice", value: spot || "openspot" },
    { option: "about-openspot", parent: "about", title: "Openspot", value: "openspot" },
    ...spots.map((one) => ({ option: `about-${one.item}`, parent: "about", title: one.title ?? one.item, value: one.item })),
    { field: "message", class: "h-32", variant: "multiline", required: true, placeholder: "Your bug, idea or question", value: message },
    { field: "contact", title: "Email or handle", placeholder: "Optional, if you want a reply", value: contact },
    { field: "details", title: "Include versions and Mac model", type: "bool", value: String(include) },
    ...(reason ? [{ text: "reason", class: "text-warn", value: reason }] : []),
    { button: "send", class: "card:hidden bg-accent", title: "Send", shortcut: "cmd+return", wait: "Sending", close: false },
  ]
}

/** The inputs of the word send: the message, the details with the spot, and the contact, each left out when empty. */
async function inputs(env, input) {
  const spot = input.about && input.about !== "openspot" ? input.about : ""
  const lines = [...(spot ? [`Spot: ${spot}`] : []), ...(input.details === "false" ? [] : await details(env))]
  const fields = [["message", input.message], ["details", lines.join("\n")], ["contact", input.contact?.trim() ?? ""]]
  return Object.fromEntries(fields.filter(([, value]) => value))
}

/** Keeps what the fields hold, and draws the sheet again with it. */
async function change(input, env) {
  await keep(env, { message: input.message ?? "", spot: input.about === "openspot" ? "" : (input.about ?? (await draft(env)).spot) })
  return page(env, { message: input.message ?? "", contact: input.contact, include: input.details !== "false" })
}

export default {
  async show(_, env) {
    return page(env, { message: (await draft(env)).message })
  },
  about: change,
  message: change,
  contact: change,
  details: change,
  async send(input, env) {
    try {
      await env.remoteSpot.send(`${(await status(env))("server")}/spots/feedback`, "send", await inputs(env, input))
    } catch (error) {
      return page(env, { message: input.message, contact: input.contact, include: input.details !== "false", reason: error.message })
    }
    await keep(env, { message: "", spot: "" })
    await env.route.close()
    await env.notify(SENT)
  },
}
