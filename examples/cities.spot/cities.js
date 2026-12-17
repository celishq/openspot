const cities = [
  { id: "berlin", name: "Berlin", zone: "Europe/Berlin" },
  { id: "new-york", name: "New York", zone: "America/New_York" },
  { id: "tokyo", name: "Tokyo", zone: "Asia/Tokyo" },
  { id: "sydney", name: "Sydney", zone: "Australia/Sydney" },
]

const minute = 60000
const day = 24 * 60

function shift(zone, at) {
  const parts = new Intl.DateTimeFormat("en-GB", {
    timeZone: zone, hourCycle: "h23", year: "numeric", month: "numeric", day: "numeric", hour: "numeric", minute: "numeric",
  }).formatToParts(new Date(at))
  const part = (type) => Number(parts.find((one) => one.type === type).value)
  const local = Date.UTC(part("year"), part("month") - 1, part("day"), part("hour"), part("minute"))
  return local / minute - Math.floor(at / minute)
}

function clock(minutes) {
  const two = (number) => String(number).padStart(2, "0")
  const left = ((minutes % day) + day) % day
  return `${two(Math.floor(left / 60))}:${two(left % 60)}`
}

function time(city, at) {
  return clock(Math.floor(at / minute) + shift(city.zone, at))
}

function row(city, at) {
  return { item: city.id, title: city.name, detail: time(city, at), icon: "globe", action: `route push ${city.id}` }
}

function page(city, at) {
  const ahead = shift(city.zone, at)
  return [
    { frame: "", title: city.name, class: "gap-inner" },
    { text: "time", class: "font-title", value: time(city, at) },
    { text: "ahead", class: "font-detail text-secondary", value: `${ahead < 0 ? "-" : "+"}${clock(Math.abs(ahead))} from UTC` },
  ]
}

function hours(home, at) {
  return Array.from({ length: 24 }, (_, hour) => {
    const call = hour * 60 - shift(home.zone, at)
    const others = cities.filter((one) => one !== home).map((one) => `${clock(call + shift(one.zone, at))} ${one.name}`)
    return { item: `plan/${home.id}/${hour}`, title: clock(hour * 60), detail: others.join(" · "), icon: "phone", action: `route push plan/${home.id}/${hour}` }
  })
}

function call(home, hour, at) {
  const start = hour * 60 - shift(home.zone, at)
  return [
    { frame: "", title: `A call at ${clock(hour * 60)} in ${home.name}`, class: "gap-inner" },
    ...cities.flatMap((one) => [
      { text: `${one.id}-time`, class: "font-title", value: clock(start + shift(one.zone, at)) },
      { text: `${one.id}-name`, class: "font-detail text-secondary", value: one.name },
    ]),
  ]
}

function plan(route, at) {
  const [, id, hour] = route.split("/")
  const home = cities.find((one) => one.id === id)
  if (!home) return cities.map((one) => ({ item: `plan/${one.id}`, title: `From ${one.name}`, icon: "phone", action: `route push plan/${one.id}` }))
  const number = Number(hour)
  if (hour === undefined || !Number.isInteger(number) || number < 0 || number > 23) return hours(home, at)
  return call(home, number, at)
}

export default {
  show(input) {
    const at = Date.now()
    const route = input["openspot.route"] || ""
    if (route === "plan" || route.startsWith("plan/")) return plan(route, at)
    const city = cities.find((one) => one.id === route)
    if (city) return page(city, at)
    return [...cities.map((one) => row(one, at)), { item: "plan", title: "Plan a call", icon: "phone", action: "route push plan" }]
  },
  search(input) {
    const query = (input["openspot.query"] || "").trim().toLowerCase()
    if (query.length < 2) return
    const at = Date.now()
    return cities.filter((city) => city.name.toLowerCase().startsWith(query)).map((city) => row(city, at))
  },
}
