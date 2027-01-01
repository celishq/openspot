/** Ad sets of a made-up shop. Each has a line for each of its last days: its CPM, CTR, CPC, spend, carts, purchases and the money they brought. */
const CAMPAIGNS = ["114 · Garden lights (DE)", "118 · Standing desks (US)", "121 · Desk lamps (UK)"]
const NAMES = [["lookalike_3pct", 0], ["broad_video", 0], ["retarget_30d", 0], ["broad_static_a", 1], ["broad_static_b", 1], ["interest_office", 1], ["creators_june", 1], ["retarget_7d", 2], ["broad_carousel", 2]]
const DAYS = ["2026-07-08", "2026-07-07", "2026-07-06", "2026-07-05"]

const noise = (seed) => ((Math.sin(seed * 12.9898) * 43758.5453) % 1 + 1) % 1
const budgets = [80, 140, 60]

const ads = NAMES.map(([name, campaign], id) => ({
  id, name, campaign, isOn: true, bid: "Lowest cap", codes: id % 3 === 1 ? ["BC=40"] : [], created: `2026-06-${20 + id}`, updated: `2026-07-0${1 + (id % 5)}`,
  days: DAYS.slice(0, id === 6 ? 2 : 4).map((date, at) => {
    const pick = (from, to, salt) => from + noise(id * 31 + at * 7 + salt) * (to - from)
    const [cpm, ctr, spend] = [pick(4, 17, 1), pick(0.6, 3.4, 2), pick(9, 46, 3)]
    const carts = Math.floor(pick(0, 7, 4)), buys = id === 4 ? 0 : Math.min(carts, Math.floor(pick(0, 4, 5)))
    return { date, cpm, ctr, cpc: cpm / (ctr * 10), spend, carts, buys, made: buys * pick(24, 90, 6) }
  }),
}))

const refuse = (words) => { throw Object.assign(new Error(words), { status: 400 }) }
const money = (value) => `$${value.toFixed(2)}`
const day = (date) => new Date(`${date}T12:00:00Z`).toLocaleDateString("en-US", { month: "short", day: "numeric", timeZone: "UTC" })
const sum = (rows, key) => rows.reduce((all, row) => all + row[key], 0)
const per = (one, other) => (other ? one / other : 0)
const last = (ad) => ad.days[0]

/** What an ad set shows in each column: one value, or one for each of its days. */
const COLUMNS = [
  ["name", "Adset Name", (ad) => [ad.name, CAMPAIGNS[ad.campaign]], (ad) => ad.name],
  ["created", "Created Date", (ad) => day(ad.created), (ad) => ad.created],
  ["updated", "Updated Date", (ad) => day(ad.updated), (ad) => ad.updated],
  ["date", "Date", (ad) => ad.days.map(({ date }) => day(date)), (ad) => last(ad).date],
  ["status", "Status", (ad) => (ad.isOn ? "Active" : "Paused"), (ad) => String(ad.isOn)],
  ["effective", "Effective Status", (ad) => (ad.isOn ? "Active" : "Paused"), (ad) => String(ad.isOn)],
  ["cpm", "CPM", (ad) => ad.days.map(({ cpm }) => money(cpm)), (ad) => last(ad).cpm],
  ["ctr", "CTR", (ad) => ad.days.map(({ ctr }) => `${ctr.toFixed(2)}%`), (ad) => last(ad).ctr],
  ["cpc", "CPC", (ad) => ad.days.map(({ cpc }) => money(cpc)), (ad) => last(ad).cpc],
  ["budget", "BGT daily", (ad) => money(budgets[ad.campaign]), (ad) => budgets[ad.campaign]],
  ["budget-all", "BGT LT", () => "$0.00", () => 0],
  ["spend", "Spend", (ad) => ad.days.map(({ spend }) => money(spend)), (ad) => last(ad).spend],
  ["carts", "A2C count", (ad) => ad.days.map(({ carts }) => carts), (ad) => last(ad).carts],
  ["cart-price", "A2C price", (ad) => ad.days.map(({ spend, carts }) => money(per(spend, carts))), (ad) => per(last(ad).spend, last(ad).carts)],
  ["buys", "Purch count", (ad) => ad.days.map(({ buys }) => buys), (ad) => last(ad).buys],
  ["cac", "CAC", (ad) => ad.days.map(({ spend, buys }) => money(per(spend, buys))), (ad) => per(last(ad).spend, last(ad).buys)],
  ["cac-4", "CAC 4D avg", (ad) => money(per(sum(ad.days, "spend"), sum(ad.days, "buys"))), (ad) => per(sum(ad.days, "spend"), sum(ad.days, "buys"))],
  ["cac-all", "CAC LT", (ad) => money(per(sum(ad.days, "spend"), sum(ad.days, "buys")) * 1.1), (ad) => per(sum(ad.days, "spend"), sum(ad.days, "buys"))],
  ["spend-all", "Spend LT", (ad) => money(sum(ad.days, "spend") * 3.4), (ad) => sum(ad.days, "spend")],
  ["romi", "ROMI", (ad) => ad.days.map(({ made, spend }) => per(made, spend).toFixed(2)), (ad) => per(last(ad).made, last(ad).spend)],
  ["romi-4", "ROMI 4D", (ad) => per(sum(ad.days, "made"), sum(ad.days, "spend")).toFixed(2), (ad) => per(sum(ad.days, "made"), sum(ad.days, "spend"))],
  ["romi-all", "ROMI LT", (ad) => (per(sum(ad.days, "made"), sum(ad.days, "spend")) * 0.9).toFixed(2), (ad) => per(sum(ad.days, "made"), sum(ad.days, "spend"))],
  ["history", "History", (ad) => ad.codes.slice(0, -1).slice(-4).reverse(), (ad) => ad.codes.length],
  ["action", "Action", (ad) => ad.codes.at(-1) ?? "", (ad) => ad.codes.at(-1) ?? ""],
]
const NUMBERS = ["cpm", "ctr", "cpc", "budget", "budget-all", "spend", "carts", "cart-price", "buys", "cac", "cac-4", "cac-all", "spend-all", "romi", "romi-4", "romi-all"]

const ACTS = [
  { button: "bid-cap", title: "Bid Cap…", icon: "arrow.up.to.line" },
  { button: "cost-cap", title: "Cost Cap…", icon: "creditcard" },
  { button: "target-roas", title: "Target ROAS…", icon: "target" },
  { button: "lowest-cap", title: "Lowest Cap", icon: "arrow.down" },
  { button: "budget", title: "Campaign Budget…", icon: "banknote" },
  { button: "stop", title: "Stop", icon: "stop.circle" },
  { button: "undo", title: "Undo Last Change", icon: "arrow.uturn.backward" },
]

/** What was before each change, the newest last. */
const before = []

/** The ad sets that a press is about: those selected, or the one of the page. */
const chosen = (input) => (input["openspot.items"] ?? [input["openspot.route"]]).map((id) => ads[Number(id)] ?? refuse("Select an ad set first."))

/** The other ad sets whose budget changes with that of `some`, since a campaign shares one. */
const shared = (some) => ads.filter((ad) => some.some(({ campaign }) => campaign === ad.campaign))

/** What a code does, such as BC=75: what it changes, from what, to what, and why a person should look twice. */
function change(code) {
  const [, word, text] = /^(BC|CC|B|LC|X)(?:=(\d*\.?\d+))?$/.exec(String(code).trim().toUpperCase()) ?? refuse("Type a code, such as BC=75, CC=75, BC=0.23, LC, B=500 or X.")
  const value = Number(text)
  const isAlone = ["LC", "X"].includes(word)
  if (isAlone && text !== undefined) refuse(`${word} takes no number.`)
  if (!isAlone && !(value > 0)) refuse(`${word} needs a number over 0, such as ${word}=75.`)
  const bid = (next, why) => ({ all: (some) => some, now: (ad) => ad.bid, next, why: () => why, run: (ad) => { ad.bid = next } })
  if (word === "LC") return bid("Lowest cap")
  if (word === "BC" && value < 1) return bid(`ROAS ${Math.round(value * 100)}%`)
  if (word === "BC") return bid(`Bid cap $${value}`, value > 200 ? "This bid cap is over $200." : undefined)
  if (word === "CC") return bid(`Cost cap $${value}`, value > 200 ? "This cost cap is over $200." : undefined)
  if (word === "X") return { all: (some) => some, now: (ad) => (ad.isOn ? "Active" : "Paused"), next: "Paused", why: () => undefined, run: (ad) => { ad.isOn = false } }
  return { all: shared, now: (ad) => money(budgets[ad.campaign]), next: money(value), why: (all) => (all.some(({ campaign }) => value > budgets[campaign] * 2) ? "This is more than twice today's budget." : undefined), run: (ad) => { budgets[ad.campaign] = value } }
}

/** Does `code` on the ad sets of a press, or first shows what it changes when it isn't sure: when those are several, or it's risky. */
function apply(input, code, isSure) {
  const { all, now, next, why, run } = change(code), some = all(chosen(input)), risk = why(some)
  if (!isSure && (some.length > 1 || risk)) return [
    { form: "apply", title: some.length === 1 ? some[0].name : `Change ${some.length} ad sets`, wait: "Changing" },
    { field: "changes", title: risk ?? "What changes", variant: "multiline", readonly: true, value: some.map((ad) => `${ad.name}: ${now(ad)} → ${next}`).join("\n") },
    { field: "code", title: "Code", value: code, readonly: true },
    { button: "apply", title: some.length === 1 ? "Change" : `Change ${some.length}` },
  ]
  before.push({ budgets: [...budgets], ads: ads.map(({ codes, bid, isOn }) => ({ codes: [...codes], bid, isOn })) })
  for (const ad of some) {
    run(ad)
    ad.codes.push(String(code).trim().toUpperCase())
  }
}

/** An action that asks for a number when it has none, then does `word` with it. */
const asks = (action, title, field, word) => (input) => {
  if (input.value !== undefined) return apply(input, `${word}=${input.value}`)
  const some = chosen(input)
  return [
    { form: action, title: `${title} · ${some.length === 1 ? some[0].name : `${some.length} ad sets`}`, wait: "Changing" },
    { field: "value", title: field, type: "number", required: true },
    { button: action, title: `Set ${title}` },
  ]
}

/** What each person looks at: the ad sets of one status, and the days of each. */
const looks = new Map()
const lookOf = (env) => looks.get(env.caller.name) ?? { status: "all", days: "all" }

/** A menu over the list, whose choice stays for the person who picked it. */
const menu = (field, value, options) => [
  { field, type: "choice", class: "self-start", value, parent: "look" },
  ...Object.entries(options).map(([option, name]) => ({ option, parent: field, title: name })),
]
const picks = (key) => (input, env) => { looks.set(env.caller.name, { ...lookOf(env), [key]: input["openspot.value"] }) }

function list(input, env) {
  const { status, days } = lookOf(env)
  const sort = input["openspot.sort"] ?? "", key = sort.replace("-", ""), way = sort.startsWith("-") ? -1 : 1
  const read = COLUMNS.find(([one]) => one === key)?.[3]
  const some = ads.filter(({ isOn }) => status === "all" || isOn === (status === "active"))
    .map((ad) => (days === "all" ? ad : { ...ad, days: ad.days.slice(0, Number(days)) }))
  const rows = read ? [...some].sort((a, b) => way * (read(a) < read(b) ? -1 : read(a) > read(b) ? 1 : 0)) : some
  return [
    { frame: "", width: "full", class: "gap-inner", detail: `${rows.length} ad sets · Updated at 17:55 UTC` },
    { box: "look", class: "flex-row gap-inner" },
    ...menu("status", status, { all: "Any Status", active: "Active", paused: "Paused" }),
    ...menu("days", days, { all: "All Days", 1: "Last Day", 2: "Last 2 Days" }),
    { box: "ads", role: "list", select: "many", pin: "action", ...Object.fromEntries(COLUMNS.map(([one, title]) => [`column.${one}`, title])), numbers: NUMBERS, sort },
    ...rows.map((ad) => ({ item: ad.id, parent: "ads", title: ad.name, detail: `${CAMPAIGNS[ad.campaign]} · ${ad.isOn ? "Active" : "Paused"}`, hides: [...(ad.isOn ? [] : ["stop"]), ...(before.length ? [] : ["undo"])], ...Object.fromEntries(COLUMNS.map(([one, , show]) => [`data.${one}`, show(ad)])) })),
    ...ACTS.map((each) => ({ ...each, scope: "item", close: false })),
  ]
}

export default {
  show: list,
  status: picks("status"),
  days: picks("days"),
  "bid-cap": asks("bid-cap", "Bid Cap", "Dollars", "BC"),
  "cost-cap": asks("cost-cap", "Cost Cap", "Dollars", "CC"),
  "target-roas": asks("target-roas", "Target ROAS", "A part of 1, such as 0.23 for 23%", "BC"),
  budget: asks("budget", "Campaign Budget", "Dollars a day for the campaign", "B"),
  "lowest-cap": (input) => apply(input, "LC"),
  stop: (input) => apply(input, "X"),
  apply: (input) => apply(input, input.code, true),
  undo() {
    const { budgets: old, ads: each } = before.pop() ?? refuse("There is nothing to undo.")
    budgets.splice(0, budgets.length, ...old)
    each.forEach((one, at) => Object.assign(ads[at], one))
  },
}
