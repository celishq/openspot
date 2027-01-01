/** The made-up shop that the spots Customers, Orders and Stripe each keep a part of: its customers, their orders and their subscriptions. */
const FIRST = ["Bea", "Carl", "Dana", "Emil", "Farah", "Goran", "Hana", "Ivo", "Jun", "Kira", "Leo", "Mina", "Nils"]
const LAST = ["Novak", "Okafor", "Petrov", "Quist", "Rossi", "Santos", "Tanaka"]
const THINGS = [["Desk lamp", 90], ["Monitor arm", 119], ["Standing desk", 489], ["Footrest", 45], ["Cable tray", 12.5]]
const PLANS = [["Basic, monthly", 9], ["Pro, monthly", 29], ["Team, yearly", 588]]

const order = (id, thing, day) => ({ id, what: THINGS[thing][0], total: THINGS[thing][1], date: `2026-12-${String(day).padStart(2, "0")}`, refunded: 0, asked: 0 })
const plan = (id, [title, price], renews) => ({ id, title, price, renews, ends: false })

export const people = [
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

export const money = (value) => `$${value.toFixed(2)}`
export const day = (date) => (date ? new Date(`${date}T12:00:00Z`).toLocaleDateString("en-US", { month: "short", day: "numeric", timeZone: "UTC" }) : "–")
export const refuse = (words) => { throw Object.assign(new Error(words), { status: 400 }) }
export const customer = (email) => people.find((one) => one.email === email)

/** Rows of what a thing is, each a name and its value. */
export const facts = (rows) => rows.map(([title, detail], at) => ({ item: `fact-${at}`, title, detail, selectable: false }))
