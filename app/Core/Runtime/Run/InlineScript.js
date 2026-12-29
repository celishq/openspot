openspot.value = function value(key, text) {
  const read = (one) => one.replace(/\\(n|\\)/g, (_, kind) => kind === "n" ? "\n" : "\\")
  return String(text || "").split("\n").filter((line) => line.startsWith(key + "=")).map((line) => read(line.slice(key.length + 1))).join("\n")
}
openspot.inTurn = ((last) => (change) => {
  const next = last.then(() => change())
  last = next.catch(() => {})
  return next
})(Promise.resolve())
openspot.gaps = function gaps(value) {
  const text = String(value)
  const gap = /\{(\p{L}[\p{L}\p{N} _-]{0,39})\}/gu
  const all = [...text.matchAll(gap)].map((match) => match[1])
  const names = all.filter((name, index) => all.findIndex((other) => other.toLowerCase() === name.toLowerCase()) === index)
  return {
    names,
    asked: names.filter((name) => !["date", "clipboard"].includes(name.toLowerCase())),
    fill: (write) => text.replace(gap, (_, name, start) => String(write(name.toLowerCase(), text.slice(0, start)))),
  }
}
openspot.handle = function handle(handlers, name, input, env, done) {
  const fail = (error) => done(false, error && error.message !== undefined ? String(error.message) : String(error), error && Number.isInteger(error.code) && error.code > 1 && error.code < 126 ? error.code : 1)
  let result
  try { result = handlers[name](input, env) } catch (error) { return fail(error) }
  Promise.resolve(result).then(openspot.answer).then((text) => done(true, text), fail)
}
openspot.answer = function answer(value) {
  const frame = (value) => {
    if (Array.isArray(value)) return value.map(frame).join("\n")
    const write = (one) => String(one).replace(/\\/g, "\\\\").replace(/\n/g, "\\n")
    let text = ""
    for (const [key, each] of Object.entries(value || {})) {
      if (each === undefined || each === null) continue
      for (const one of Array.isArray(each) ? each : [each]) text += `${key}=${write(key === "sheet" && Array.isArray(one) ? frame(flat(one)) : one)}\n`
    }
    return text
  }
  if (value === undefined || value === null) return ""
  if (typeof value === "string") return value
  if (typeof value === "boolean") return value ? "true" : ""
  const flat = (blocks, parent) => blocks.flatMap((one) => {
    if (Array.isArray(one)) return flat(one, parent)
    const { children, ...block } = one || {}
    if (parent !== undefined && block.parent !== undefined) throw new Error(`Block \`${Object.values(block)[0]}\` is inside \`${parent}\`, so remove its \`parent\`.`)
    const [kind, ...keys] = Object.entries(block)
    return [parent === undefined ? block : Object.fromEntries([kind, ["parent", parent], ...keys]), ...(children ? flat(children, kind[1]) : [])]
  })
  if (Array.isArray(value)) return frame(flat(value))
  return "out=\n" + frame(value)
}
openspot.env = function env(call, spec, bindings, settings, mac) {
  const failure = (argv, answer) => Object.assign(new Error(answer.errors || `openspot ${argv.join(" ")} exited ${answer.code}.`), { cause: answer.code })
  const run = async (argv, input, options) => {
    const answer = await openspot.ask(call, argv, input, options)
    if (answer.code !== 0) throw failure(argv, answer)
    return answer
  }
  const listed = (value) => (Array.isArray(value) ? value : [value]).filter((one) => one !== undefined && one !== null)
  const pairs = (values) => Object.entries(values || {}).flatMap(([key, each]) => listed(each).map((one) => `${key}=${one}`))
  const words = (slots, args) => {
    const argv = []
    const options = args[slots.filter((slot) => !slot.option).length] || {}
    const open = slots.findIndex((slot) => !slot.option && slot.kind !== "word")
    const ordered = open < 0 ? slots : [...slots.slice(0, open), ...slots.slice(open).filter((slot) => slot.option), ...slots.slice(open).filter((slot) => !slot.option)]
    let index = 0
    for (const slot of ordered) {
      const value = slot.option ? options[slot.key] : args[index++]
      if (value === undefined || value === null || (slot.option && value === false)) continue
      if (slot.kind === "flag") argv.push(slot.option)
      else if (slot.option) for (const one of listed(value)) argv.push(slot.option, String(one))
      else if (slot.kind === "pairs") argv.push(...pairs(value))
      else argv.push(...listed(value).map(String))
    }
    return argv
  }
  const env = { settings, locale: mac.locale, currency: mac.currency }
  for (const [noun, verbs] of Object.entries(spec)) {
    const command = (verb) => async (...args) => {
      const options = args[verb.slots.filter((slot) => !slot.option).length] || {}
      const answer = await run([...verb.words, ...words(verb.slots, args)], options.stdin, options)
      return options.bytes === true ? answer.output : answer.output.replace(/\n$/, "")
    }
    env[noun] = verbs[""] ? command(verbs[""]) : {}
    for (const [method, verb] of Object.entries(verbs)) {
      if (method !== "") env[noun][method] = command(verb)
    }
  }
  env.cache = {
    get: async (name) => openspot.read(String(name)),
    set: async (name, value) => {
      const failure = openspot.keep(String(name), String(value))
      if (failure) throw new Error(failure)
    },
  }
  env.fetch = async (url, init = {}) => {
    if (init.authorize !== undefined && typeof init.authorize !== "boolean") throw new TypeError("env.fetch takes authorize: true or false.")
    const answer = await openspot.fetch(call, String(url), String(init.method || "GET"), init.headers || {}, init.body === undefined || init.body === null ? null : String(init.body), init.authorize === true)
    if (answer.error) throw Object.assign(new Error(answer.message), { cause: answer.error })
    return {
      ok: answer.status >= 200 && answer.status < 300,
      status: answer.status,
      url: answer.url,
      headers: { get: (name) => answer.headers[String(name).toLowerCase()] ?? null },
      text: async () => answer.body,
      json: async () => JSON.parse(answer.body),
    }
  }
  const notify = env.notify
  if (notify) env.notify = Object.assign(async (value, options) => Array.isArray(value)
    ? (await run(["notify", ...words(spec.notify[""].slots.filter((slot) => slot.option), [options])], openspot.answer(value))).output.replace(/\n$/, "")
    : notify(value, options), notify)
  env.emit = async (event, values) => { await run(["emit", event, ...pairs(values)]) }
  env.open = async (target, { reveal } = {}) => {
    const isSpot = !/^[/~.]|:/.test(target)
    await run(isSpot ? ["spot", "open", target] : ["open", target, ...(reveal ? ["--reveal"] : [])])
  }
  env.words = (id, words, detail, { parent, class: style } = {}) => [{ text: id, parent, class: style, value: words }, { text: `${id}-detail`, parent, class: "font-detail text-secondary", value: detail }]
  env.group = (id, title, parent) => [{ text: `${id}-head`, parent, class: "font-section", value: title }, { box: id, parent }]
  env.item = (block, press) => press ? [block, { button: "press", parent: block.item, title: press }] : [block]
  for (const name of bindings) {
    env[name] = new Proxy({}, {
      get: (_, action) => typeof action !== "string" || action === "then" ? undefined : async (inputs, options) => {
        const given = Object.entries(inputs || {})
        const stream = given.find(([, value]) => value instanceof Uint8Array)
        const argv = ["run", `${name}.${action}`, ...pairs(Object.fromEntries(given.filter(([, value]) => !(value instanceof Uint8Array))))]
        const answer = await openspot.ask(call, argv, stream && stream[1], options)
        if (answer.code === 4) return null
        if (answer.code !== 0) throw failure(argv, answer)
        return options && options.bytes === true ? answer.output : answer.values
      },
    })
  }
  return env
}
