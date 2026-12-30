const page = 50
const names = ["Alice Moore", "Omar Haddad", "Maria Santos", "Lea Fischer", "Yuki Tanaka", "Noah Okafor", "Ines Dubois", "Priya Raman"]
const states = ["Paid", "Paid", "Refunded", "Paid", "Waiting", "Paid", "Failed"]
const countries = ["Germany", "Japan", "Brazil", "France", "Sweden"]

const orders = Array.from({ length: 400 }, (_, at) => {
  const customer = names[(at * 7) % names.length]
  return {
    id: 1042 - at,
    customer,
    total: ((at * 7919) % 24000) / 100 + 4,
    status: states[(at * 5) % states.length],
    items: ((at * 3) % 12) + 1,
    email: `${customer.toLowerCase().replace(" ", ".")}@example.com`,
    country: countries[(at * 3) % countries.length],
  }
})

const columns = { id: "Order", customer: "Customer", total: "Total", status: "Status", items: "Items", email: "Email", country: "Country" }

const words = (order) => ({ ...order, id: `#${order.id}`, total: `$${order.total.toFixed(2)}` })

const prefixed = (prefix, values) => Object.fromEntries(Object.entries(values).map(([key, value]) => [`${prefix}.${key}`, value]))

function row(order) {
  const shown = words(order)
  return { item: order.id, parent: "orders", title: `${shown.id} · ${order.customer}`, detail: order.status, action: `route push ${order.id}`, ...prefixed("data", shown) }
}

function sorted(rows, sort) {
  const key = sort.replace("-", "")
  if (!(key in columns)) return rows
  const way = sort.startsWith("-") ? -1 : 1
  return [...rows].sort((one, other) => way * (one[key] < other[key] ? -1 : one[key] > other[key] ? 1 : 0))
}

function list(input) {
  const sort = input["openspot.sort"] || "-id"
  const typed = (input["openspot.value"] || "").toLowerCase().split(/\s+/)
  const found = orders.filter((order) => {
    const text = Object.values(words(order)).join(" ").toLowerCase()
    return typed.every((word) => text.includes(word))
  })
  const rows = sorted(found, sort)
  const start = rows.findIndex((order) => String(order.id) === input["openspot.after"]) + 1
  return [
    { frame: "" },
    { box: "orders", role: "list", ...prefixed("column", columns), numbers: ["total", "items"], sort },
    ...rows.slice(start, start + page).map(row),
  ]
}

function detail(order) {
  const shown = words(order)
  return [
    { frame: "", title: `Order ${shown.id}` },
    ...Object.entries(columns).slice(1).map(([key, title]) => ({ item: key, title, detail: shown[key], selectable: false })),
  ]
}

export default {
  show(input) {
    const order = orders.find((one) => String(one.id) === input["openspot.route"])
    return order ? detail(order) : list(input)
  },
  "openspot.sheet.text": list,
  "openspot.sheet.more": list,
}
