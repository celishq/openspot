import { customer, facts, money, people, refuse } from "../../shop.js"

/** How long Stripe takes to answer, in milliseconds, so the page of a customer shows how it waits for one part. */
const SLOW = 1200
const icon = "arrow.triangle.2.circlepath"

const all = () => people.flatMap((one) => one.subs.map((sub) => ({ one, sub, id: `${one.email}/${sub.id}` })))
const found = (input) => all().find(({ id }) => id === (input["openspot.item"] ?? input["openspot.route"])) ?? refuse("This subscription is gone.")
const act = (sub, scope) => (sub.ends ? { button: "resume", title: "Resume Subscription", icon: "arrow.clockwise", scope, close: false } : { button: "cancel", title: "Cancel Subscription…", icon: "xmark.circle", scope, close: false })

/** The subscriptions that hold every word that a person typed, or the first active ones. */
function list(input) {
  const typed = String(input["openspot.value"] ?? "").toLowerCase()
  const shown = all().filter(({ one, sub }) => (typed ? typed.split(/\s+/).every((word) => `${one.name} ${one.email} ${sub.title}`.toLowerCase().includes(word)) : !sub.ends))
  return [{ frame: "" }, ...shown.slice(0, 60).map(({ one, sub, id }) => ({ item: id, title: `${one.name} · ${sub.title}`, detail: `${money(sub.price)} · ${sub.ends ? "Ends" : "Renews"} ${sub.renews}`, icon, "entity.customer": one.email, action: `route push ${id}`, hides: sub.ends ? "cancel" : "resume" })), act({ ends: false }, "item"), act({ ends: true }, "item")]
}

export default {
  "openspot.sheet.text": (input) => (input["openspot.route"] ? [] : list(input)),
  show(input) {
    if (!input["openspot.route"]) return list(input)
    const { one, sub } = found(input)
    return [{ frame: "", title: sub.title, icon }, ...facts([["Price", money(sub.price)], [sub.ends ? "Ends" : "Renews", sub.renews], ["Customer", one.name]]), { ...act(sub, "spot"), pin: "bottom" }]
  },
  async subscriptions({ customer: email }) {
    await new Promise((resolve) => setTimeout(resolve, SLOW))
    const mine = all().filter(({ one }) => one.email === email)
    return mine.length ? [{ frame: "", title: "Subscriptions" }, ...mine.map(({ sub, id }) => ({ item: id, title: sub.title, detail: `${money(sub.price)} · ${sub.ends ? "Ends" : "Renews"} ${sub.renews}`, icon, action: `route push ${id}`, hides: sub.ends ? "cancel" : "resume" })), act({ ends: false }, "item"), act({ ends: true }, "item")] : []
  },
  cancel(input) {
    const { one, sub } = found(input)
    if (!input.when) return [
      { form: "cancel", title: `Cancel ${sub.title}`, wait: "Cancelling" },
      { field: "when", title: "When", type: "choice", value: "end" },
      { option: "end", parent: "when", title: `On ${sub.renews}` },
      { option: "now", parent: "when", title: "Now, with no refund" },
      { button: "cancel", title: "Cancel Subscription" },
    ]
    if (input.when === "now") one.subs = one.subs.filter((each) => each !== sub)
    else sub.ends = true
  },
  resume(input) { found(input).sub.ends = false },
  "cancel-all"({ customer: email }) {
    const { subs = [] } = customer(email) ?? {}
    if (!subs.some(({ ends }) => !ends)) refuse("There is no active subscription.")
    for (const sub of subs) sub.ends = true
  },
}
