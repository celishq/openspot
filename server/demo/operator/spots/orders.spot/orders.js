import { customer, day, facts, money, people, refuse } from "../../shop.js"

/** A refund over this waits for approval. */
const LIMIT = 100
const PAGE = 40
const left = ({ total, refunded, asked }) => total - refunded - asked
const said = (one) => (one.asked ? "Refund waits for approval" : one.refunded ? (left(one) ? `${money(one.refunded)} refunded` : "Refunded") : "Paid")
const all = () => people.flatMap((one) => one.orders.map((order) => ({ ...order, one }))).sort((a, b) => b.id - a.id)
const refund = (scope) => ({ button: "refund", title: "Refund…", icon: "arrow.uturn.backward", scope, close: false, ...(scope === "spot" ? { pin: "bottom" } : {}) })
const row = (each) => ({ item: each.id, title: `#${each.id} · ${each.what}`, detail: `${money(each.total)} · ${day(each.date)} · ${said(each)}`, icon: "shippingbox", action: `route push order/${each.id}`, hides: left(each) > 0 ? [] : ["refund"] })

async function list(input, env) {
  const route = input["openspot.route"]
  if (route) return page(route.split("/")[1])
  const typed = String(input["openspot.value"] ?? "").toLowerCase().split(/\s+/)
  const found = all().filter((each) => typed.every((word) => `#${each.id} ${each.what} ${each.one.name} ${each.one.email}`.toLowerCase().includes(word)))
  const start = found.findIndex(({ id }) => String(id) === String(input["openspot.after"])) + 1
  return [
    { frame: "" },
    ...(input["openspot.after"] || input["openspot.value"] ? [] : (await env.job.waiting()).map((each) => ({ ...each, parent: "orders", pin: "top", "data.id": "Waiting", "data.what": each.detail ?? each.title }))),
    { box: "orders", role: "list", "column.id": "Order", "column.what": "Item", "column.customer": "Customer", "column.date": "Placed", "column.state": "Payment", "column.total": "Total", numbers: "total" },
    ...found.slice(start, start + PAGE).map((each) => ({ ...row(each), parent: "orders", "entity.customer": each.one.email, "data.id": `#${each.id}`, "data.what": each.what, "data.customer": each.one.name, "data.date": day(each.date), "data.state": said(each), "data.total": money(each.total) })),
    refund("item"),
  ]
}

function page(id) {
  const found = all().find((each) => String(each.id) === id) ?? refuse("This order is gone.")
  return [{ frame: "", title: `Order #${id}`, icon: "shippingbox" }, ...facts([["Item", found.what], ["Total", money(found.total)], ["Placed", day(found.date)], ["Payment", said(found)], ["Customer", found.one.name]]), ...(left(found) > 0 ? [refund("spot")] : [])]
}

function pay(action, id, { amount, reason }, env) {
  const one = people.flatMap(({ orders }) => orders).find((each) => String(each.id) === String(id)) ?? refuse("There is no order to refund.")
  if (one.asked) refuse(`A refund of #${one.id} already waits for approval.`)
  if (amount === undefined) return [
    { form: action, title: `Refund #${one.id} · ${one.what}`, wait: "Refunding" },
    { field: "amount", title: `Amount, up to ${money(left(one))}`, type: "number", value: left(one).toFixed(2), required: true },
    { field: "reason", title: "Reason", placeholder: "Optional", value: reason },
    { button: action, title: "Refund" },
  ]
  if (!(amount > 0 && amount <= left(one))) refuse(`Enter an amount up to ${money(left(one))}.`)
  if (amount <= LIMIT) one.refunded += amount
  else {
    one.asked = amount
    return env.job.start("large-refund", { id: one.id, amount, reason }, { title: `Refund ${money(amount)} of #${one.id}` })
  }
}

export default {
  show: list,
  "openspot.sheet.text": list,
  "openspot.sheet.more": (input, env) => (input["openspot.route"] ? [] : list(input, env)),
  "customer-orders": ({ customer: email }) => {
    const { orders = [] } = customer(email) ?? {}
    return orders.length ? [{ frame: "", title: "Orders" }, ...orders.map(row), refund("item")] : []
  },
  refund: (input, env) => pay("refund", input["openspot.item"] ?? String(input["openspot.route"]).split("/")[1], input, env),
  "refund-last": (input, env) => pay("refund-last", customer(input.customer)?.orders.find((each) => left(each) > 0)?.id, input, env),
  jobs: {
    async "large-refund"({ id, amount, reason }, job) {
      const { one, ...order } = all().find((each) => each.id === id)
      const kept = one.orders.find((each) => each.id === id)
      try {
        await job.approval("approve", { show: { order: `#${id} · ${order.what}`, customer: one.name, amount: money(amount), ...(reason ? { reason } : {}) } })
        await job.step("pay", () => {
          kept.refunded += amount
          kept.asked = 0
        })
      } catch (error) {
        if (String(error).includes("It ended as")) kept.asked = 0
        throw error
      }
    },
  },
}
