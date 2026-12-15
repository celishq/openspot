const API = "https://api.openspot.sh/feedback"
const SENT = "Sent. Thank you for your feedback."
const OFFLINE = "Your Mac is offline. Connect to the internet, then send it again."
const UNREACHED = "Openspot couldn't reach its server. Try again in a minute."

/** The draft: the message typed so far and the spot it is about. */
function draft(env) {
  const kept = env.cache.get("draft")
  return kept ? JSON.parse(kept.value) : { message: "", spot: "" }
}

/** Keeps the draft with each of `changes`. */
function keep(env, changes) {
  env.cache.set("draft", JSON.stringify({ ...draft(env), ...changes }))
}

/** Whether an account is signed in. */
async function signedIn(env) {
  return /^signedIn=true$/m.test(await env.account.show())
}

/** The app's version, the version of macOS and the model of the Mac, one a line. */
async function details(env) {
  const status = await env.app.status()
  const key = (name) => status.match(new RegExp(`^${name}=(.*)$`, "m"))?.[1] ?? "unknown"
  return [`Openspot ${key("version")}`, `macOS ${key("macos")}`, key("model")]
}

/** The sheet: the message, the contact while signed out, the switch of details, what a send includes, and the reason of a send that failed. */
async function page(env, { message, contact = "", include = true, reason = "" }) {
  const { spot } = draft(env)
  const includes = [...(include ? await details(env) : []), ...(spot ? [`the spot ${spot}`] : [])]
  return [
    { frame: "", class: "gap-section", ...(spot ? { title: `Feedback about ${spot}` } : {}) },
    { field: "message", class: "grow", variant: "multiline", required: true, placeholder: "What should we fix or add?", value: message },
    ...((await signedIn(env)) ? [] : [{ field: "contact", title: "Email or handle", placeholder: "Optional, if you want a reply", value: contact }]),
    { field: "details", title: "Include details", type: "bool", value: String(include) },
    { text: "includes", class: "text-secondary", value: includes.length ? `Sends ${includes.join(", ")}` : "Sends only your message" },
    ...(reason ? [{ text: "reason", class: "text-warn", value: reason }] : []),
    { box: "foot", class: "card:hidden gap-inner pt-4" },
    { button: "send", parent: "foot", class: "bg-accent", title: "Send", shortcut: "cmd+return", wait: "Sending", close: false },
    { button: "cancel", parent: "foot", title: "Cancel", close: false },
  ]
}

/** The JSON of a send: the message, the details and the spot, and the contact of a send that is not signed. */
async function body(env, input, signed) {
  const { spot } = draft(env)
  const lines = [...(spot ? [`Spot: ${spot}`] : []), ...(input.details === "false" ? [] : await details(env))]
  return JSON.stringify({
    message: input.message,
    ...(lines.length ? { details: lines.join("\n") } : {}),
    ...(!signed && input.contact?.trim() ? { contact: input.contact.trim() } : {}),
  })
}

/** Posts the feedback, signed when an account can sign it; the answer, or the reason it never came. */
async function post(env, input) {
  const send = async (signed) => env.fetch(API, { method: "POST", headers: { "Content-Type": "application/json" }, body: await body(env, input, signed), authorize: signed })
  try {
    return await send(true)
  } catch (error) {
    if (error.cause !== "no-account") throw error
    return send(false)
  }
}

/** Keeps what the fields hold, and draws the sheet again with it. */
async function change(input, env) {
  keep(env, { message: input.message ?? "" })
  return page(env, { message: input.message ?? "", contact: input.contact, include: input.details !== "false" })
}

export default {
  show(_, env) {
    return page(env, { message: draft(env).message })
  },
  async about({ "openspot.item": spot }, env) {
    keep(env, { spot })
    await env.open("openspot/feedback")
  },
  message: change,
  contact: change,
  details: change,
  async cancel(_, env) {
    await env.route.close()
  },
  async send(input, env) {
    let answer
    try {
      answer = await post(env, input)
    } catch (error) {
      return page(env, { message: input.message, contact: input.contact, include: input.details !== "false", reason: error.cause === "offline" ? OFFLINE : UNREACHED })
    }
    if (!answer.ok) {
      const reason = await answer.json().then((json) => json.error, () => undefined)
      return page(env, { message: input.message, contact: input.contact, include: input.details !== "false", reason: reason ?? UNREACHED })
    }
    keep(env, { message: "", spot: "" })
    await env.route.close()
    await env.notify(SENT)
  },
}
