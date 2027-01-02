import { customer, day, people, refuse } from "../../shop.js"

const PAGE = 40
const COLUMNS = { name: "Name", email: "Email", since: "Customer since", last: "Last order" }
const cells = (one) => ({ name: one.name, email: one.email, since: one.since, last: day(one.orders[0]?.date) })
const value = (one, key) => (key === "last" ? one.orders[0]?.date ?? "" : key === "since" ? new Date(`1 ${one.since}`).getTime() : cells(one)[key])
const prefixed = (prefix, values) => Object.fromEntries(Object.entries(values).map(([key, one]) => [`${prefix}.${key}`, one]))
const row = (one) => ({ item: one.email, title: one.name, detail: one.email, "entity.customer": one.email })

function list(input) {
  if (input["openspot.route"]) return input["openspot.after"] ? [] : page(input["openspot.route"])
  const sort = input["openspot.sort"] || "-last", key = sort.replace("-", ""), way = sort.startsWith("-") ? -1 : 1
  const typed = String(input["openspot.value"] ?? "").toLowerCase().split(/\s+/)
  const found = people.filter((one) => { const text = [one.name, one.email, ...one.orders.map(({ id }) => `#${id}`)].join(" ").toLowerCase(); return typed.every((word) => text.includes(word)) })
    .sort((a, b) => way * (value(a, key) < value(b, key) ? -1 : value(a, key) > value(b, key) ? 1 : 0))
  const start = found.findIndex(({ email }) => email === input["openspot.after"]) + 1
  return [{ frame: "" }, { box: "people", role: "list", ...prefixed("column", COLUMNS), sort }, ...found.slice(start, start + PAGE).map((one) => ({ ...row(one), parent: "people", ...prefixed("data", cells(one)) }))]
}

/** One customer: what this spot knows, then what each other spot does. */
function page(email) {
  const one = customer(email)
  return [
    { frame: "", title: one?.name ?? email, detail: one ? email : "No account", icon: "person", "entity.customer": email },
    ...(one ? [{ item: "since", title: `Customer since ${one.since}`, selectable: false }] : []),
    { box: "orders", from: "orders.customer-orders" },
    { box: "rest", from: "customer" },
  ]
}

export default {
  show: list,
  "openspot.sheet.text": list,
  "openspot.sheet.more": list,
  search(input) {
    const text = String(input["openspot.query"] ?? "").toLowerCase()
    return text.length < 2 ? [] : people.filter((one) => `${one.name} ${one.email}`.toLowerCase().includes(text)).slice(0, 5).map((one) => ({ ...row(one), icon: "person" }))
  },
  delete({ customer: key, email }) {
    const one = customer(key) ?? refuse("This account was deleted.")
    if (email === undefined) return [
      { form: "delete", title: `Delete ${one.name}`, wait: "Deleting" },
      { field: "email", title: `Type ${one.email} to confirm`, required: true },
      { button: "delete", title: "Delete Account" },
    ]
    if (email.trim().toLowerCase() !== one.email) refuse(`This isn't ${one.email}.`)
    people.splice(people.indexOf(one), 1)
  },
}
