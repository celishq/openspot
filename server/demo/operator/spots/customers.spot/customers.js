const PAGE = 40
const FIRST = ["Bea", "Carl", "Dana", "Emil", "Farah", "Goran", "Hana", "Ivo", "Jun", "Kira", "Leo", "Mina", "Nils"]
const LAST = ["Novak", "Okafor", "Petrov", "Quist", "Rossi", "Santos", "Tanaka"]
const THINGS = [["Desk lamp", 90], ["Monitor arm", 119], ["Standing desk", 489], ["Footrest", 45], ["Cable tray", 12.5]]
const PLANS = [["Basic, monthly", 9], ["Pro, monthly", 29], ["Team, yearly", 588]]
const LIMIT = 100

const order = (id, thing, day) => ({ id, what: THINGS[thing][0], total: THINGS[thing][1], date: `2026-12-${String(day).padStart(2, "0")}`, refunded: 0, asked: 0 })
const plan = (id, [title, price], renews) => ({ id, title, price, renews, ends: false })

const people = [
  { name: "Alice Moore", email: "alice@example.com", since: "March 2024", subs: [plan("pro", PLANS[1], "Jan 14"), plan("seats", ["Extra seats × 3", 36], "Jan 14")], orders: [order(1042, 0, 28), order(1017, 2, 9), { ...order(988, 4, 1), refunded: 12.5 }] },
  { name: "Omar Haddad", email: "omar@example.com", since: "June 2023", subs: [], orders: [order(1041, 1, 27)] },
  ...Array.from({ length: 118 }, (_, at) => {
    const name = `${FIRST[at % 13]} ${LAST[(at * 4 + Math.floor(at / 13)) % 7]}`
    return {
      name, email: `${name.toLowerCase().replace(" ", ".")}${at > 90 ? at : ""}@example.com`, since: `${["May", "July", "January", "August"][at % 4]} ${2023 + (at % 4)}`,
      subs: at % 3 ? [plan("plan", PLANS[at % 5 % 3], `Jan ${3 + (at % 25)}`)] : [],
      orders: at % 7 === 6 ? [] : [order(1040 - at * 3, (at * 3) % 5, 26 - Math.floor(at / 5))],
    }
  }),
]

const money = (value) => `$${value.toFixed(2)}`
const day = (date) => (date ? new Date(`${date}T12:00:00Z`).toLocaleDateString("en-US", { month: "short", day: "numeric", timeZone: "UTC" }) : "–")
const left = ({ total, refunded, asked }) => total - refunded - asked
const last = ({ orders }) => orders.find((one) => left(one) > 0)
const active = ({ subs }) => subs.filter(({ ends }) => !ends)
const refuse = (words) => { throw Object.assign(new Error(words), { status: 400 }) }

const cells = (one) => {
  const [first, ...rest] = one.subs
  return { name: one.name, email: one.email, plan: first ? (rest.length ? `${first.title.split(",")[0]} + ${rest.length}` : first.title) : "–", last: day(one.orders[0]?.date) }
}
const columns = { name: "Name", email: "Email", plan: "Subscription", last: "Last order" }
const value = (one, key) => (key === "last" ? one.orders[0]?.date ?? "" : cells(one)[key])
const prefixed = (prefix, values) => Object.fromEntries(Object.entries(values).map(([key, one]) => [`${prefix}.${key}`, one]))

/** The acts on a customer, for their row or for their page. */
const acts = (one, scope) => [
  { button: "refund-last", title: "Refund Last Order…", icon: "arrow.uturn.backward", scope, close: false },
  { button: "cancel-all", title: "Cancel All Subscriptions", icon: "xmark.circle", scope, close: false },
  { button: "delete", title: "Delete Account…", icon: "trash", scope, close: false },
].filter(({ button }) => !one || !hidden(one).includes(button))
const hidden = (one) => [...(last(one) ? [] : ["refund-last"]), ...(active(one).length ? [] : ["cancel-all"])]

function list(input) {
  const sort = input["openspot.sort"] || "-last", key = sort.replace("-", ""), way = sort.startsWith("-") ? -1 : 1
  const typed = String(input["openspot.value"] ?? "").toLowerCase().split(/\s+/)
  const found = people.filter((one) => { const text = [one.name, one.email, ...one.orders.map(({ id }) => `#${id}`)].join(" ").toLowerCase(); return typed.every((word) => text.includes(word)) })
    .sort((a, b) => way * (value(a, key) < value(b, key) ? -1 : value(a, key) > value(b, key) ? 1 : 0))
  const start = found.findIndex(({ email }) => email === input["openspot.after"]) + 1
  return [
    { frame: "" },
    { box: "people", role: "list", ...prefixed("column", columns), sort },
    ...found.slice(start, start + PAGE).map((one) => ({ item: one.email, parent: "people", title: one.name, detail: one.email, action: `route push customer/${one.email}`, hides: hidden(one), ...prefixed("data", cells(one)) })),
    ...acts(undefined, "item"),
  ]
}

const saidOf = (one) => (one.asked ? "Refund waits for approval" : one.refunded ? (left(one) ? `${money(one.refunded)} refunded` : "Refunded") : "Paid")
const subWords = ({ price, renews, ends }) => `${money(price)} · ${ends ? "Ends" : "Renews"} ${renews}`

function customer(one) {
  const group = (box, title, items, none) => [{ box, parent: "all", title }, ...(items.length ? items.map((item) => ({ ...item, parent: box })) : [{ item: `${box}-none`, parent: box, title: none, selectable: false }])]
  return [
    { frame: "", title: one.name, detail: one.email },
    { box: "all", role: "list" },
    ...group("subs", "Subscriptions", one.subs.map((sub) => ({ item: `sub/${sub.id}`, title: sub.title, detail: subWords(sub), icon: "arrow.triangle.2.circlepath", action: `route push customer/${one.email}/sub/${sub.id}`, hides: ["refund", sub.ends ? "cancel" : "resume"] })), "No active subscriptions"),
    ...group("orders", "Orders", one.orders.map((each) => ({ item: `order/${each.id}`, title: `#${each.id} · ${each.what}`, detail: `${money(each.total)} · ${day(each.date)} · ${saidOf(each)}`, icon: "shippingbox", action: `route push customer/${one.email}/order/${each.id}`, hides: ["cancel", "resume", ...(left(each) > 0 ? [] : ["refund"])] })), "No orders"),
    { box: "account", parent: "all", title: "Account" },
    { item: "since", parent: "account", title: `Customer since ${one.since}`, detail: one.email, icon: "person", selectable: false },
    { button: "refund", title: "Refund…", icon: "arrow.uturn.backward", scope: "item", close: false },
    { button: "cancel", title: "Cancel Subscription…", icon: "xmark.circle", scope: "item", close: false },
    { button: "resume", title: "Resume Subscription", icon: "arrow.clockwise", scope: "item", close: false },
    ...acts(one, "spot"),
  ]
}

const facts = (rows) => rows.map(([title, detail], at) => ({ item: `fact-${at}`, title, detail, selectable: false }))

function page(route) {
  const [, email, kind, id] = route.split("/"), one = people.find((each) => each.email === email)
  if (!one) return [{ frame: "", title: email }, { item: "gone", title: "This account was deleted", detail: "Its orders stay in your books.", selectable: false }]
  if (kind === "sub") {
    const sub = one.subs.find((each) => each.id === id)
    if (!sub) return customer(one)
    return [{ frame: "", title: sub.title }, ...facts([["Price", money(sub.price)], [sub.ends ? "Ends" : "Renews", sub.renews], ["Customer", one.name]]), sub.ends ? { button: "resume", title: "Resume Subscription", icon: "arrow.clockwise", scope: "spot", close: false } : { button: "cancel", title: "Cancel Subscription…", icon: "xmark.circle", scope: "spot", close: false }]
  }
  if (kind === "order") {
    const found = one.orders.find((each) => String(each.id) === id)
    return [{ frame: "", title: `Order #${id}` }, ...facts([["Item", found.what], ["Total", money(found.total)], ["Placed", day(found.date)], ["Payment", saidOf(found)], ["Customer", one.name]]), ...(left(found) > 0 ? [{ button: "refund", title: "Refund…", icon: "arrow.uturn.backward", scope: "spot", close: false }] : [])]
  }
  return customer(one)
}

/** The customer, the subscription and the order that a press is about, from its row or from the page it was made on. */
function about(input) {
  const item = String(input["openspot.item"] ?? ""), route = String(input["openspot.route"] ?? "")
  const one = people.find(({ email }) => email === (route.split("/")[1] ?? item)) ?? refuse("This account was deleted.")
  const [kind, id] = item.includes("/") ? item.split("/") : route.split("/").slice(2)
  return { one, sub: kind === "sub" ? one.subs.find((each) => each.id === id) : undefined, order: kind === "order" ? one.orders.find((each) => String(each.id) === id) : undefined }
}

function pay(action, one, input) {
  if (!one) refuse("There is no order to refund.")
  const { amount, reason } = input
  if (amount === undefined) return [
    { form: action, title: `Refund #${one.id} · ${one.what}`, wait: "Refunding" },
    { field: "amount", title: `Amount, up to ${money(left(one))}`, type: "number", value: left(one).toFixed(2), required: true },
    { field: "reason", title: "Reason", placeholder: "Optional", value: reason },
    { button: action, title: "Refund" },
  ]
  if (!(amount > 0 && amount <= left(one))) refuse(`Enter an amount up to ${money(left(one))}.`)
  if (amount > LIMIT) one.asked += amount
  else one.refunded += amount
}

/** The blocks of a page, less the items that `text` doesn't find. */
const matching = (blocks, text = "") => blocks.filter(({ item, title, detail }) => !item || `${title} ${detail ?? ""}`.toLowerCase().includes(text.toLowerCase().trim()))

export default {
  show: (input) => (input["openspot.route"] ? page(input["openspot.route"]) : list(input)),
  "openspot.sheet.text": (input) => (input["openspot.route"] ? matching(page(input["openspot.route"]), input["openspot.value"]) : list(input)),
  "openspot.sheet.more": (input) => (input["openspot.route"] ? [] : list(input)),
  search(input) {
    const text = String(input["openspot.query"] ?? "").toLowerCase()
    return text.length < 2 ? [] : people.filter((one) => `${one.name} ${one.email}`.toLowerCase().includes(text)).slice(0, 5).map((one) => ({ item: one.email, title: one.name, detail: one.email, icon: "person", action: `route push customer/${one.email}` }))
  },
  refund: (input) => pay("refund", about(input).order, input),
  "refund-last": (input) => pay("refund-last", last(about(input).one), input),
  cancel(input) {
    const { one, sub } = about(input)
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
  resume(input) { about(input).sub.ends = false },
  "cancel-all"(input) { for (const sub of about(input).one.subs) sub.ends = true },
  delete(input) {
    const { one } = about(input)
    if (input.email === undefined) return [
      { form: "delete", title: `Delete ${one.name}`, wait: "Deleting" },
      { field: "email", title: `Type ${one.email} to confirm`, required: true },
      { button: "delete", title: "Delete Account" },
    ]
    if (input.email.trim().toLowerCase() !== one.email) refuse(`This isn't ${one.email}.`)
    people.splice(people.indexOf(one), 1)
  },
}
