/** The file that keeps the words, in the data folder of the spot. */
const file = "words.json"

/** The days until a word comes back from each box, when Review After names none. */
const usualCadence = [1, 2, 4, 8, 16]

/** The box of the word at which its reverse starts. */
const reverseBox = 3

/** The most pages of a card. */
const mostPages = 20

/** The deck of a first word that names none. */
const firstDeck = "Words"

/** The groups of the list, each a state with its title. */
const groups = [["new", "New"], ["learning", "Learning"], ["learned", "Learned"]]

/** What the person's agent gets to add words. */
const agentPrompt = `Add words to my flashcards in Openspot. Ask me which language, topic and level I want, and how many words.

Then add them all in one call, one word per line, as word | translation | example sentence:

openspot spot run words add deck="Spanish" words="la cuchara | the spoon | Necesito una cuchara.
el vaso | the glass | Un vaso de agua, por favor."

Give a noun its article, and keep each example short. The call skips a word I already have. To see my words, run: openspot spot run words list`

// Days

/** The day of a time where the Mac is, some days later, such as `2026-12-24`. */
function dayOf(time, later = 0) {
  const day = new Date(time.getFullYear(), time.getMonth(), time.getDate() + later)
  return [day.getFullYear(), String(day.getMonth() + 1).padStart(2, "0"), String(day.getDate()).padStart(2, "0")].join("-")
}

/** A day as the list says it, such as `Tomorrow`. */
function dayWords(day, now) {
  if (day <= dayOf(now)) return "Today"
  if (day === dayOf(now, 1)) return "Tomorrow"
  const [year, month, date] = day.split("-").map(Number)
  const today = new Date(now.getFullYear(), now.getMonth(), now.getDate())
  return `In ${Math.round((new Date(year, month - 1, date) - today) / 86400000)} days`
}

/** When a card that you put off comes back, in milliseconds. */
function laterEnd(choice, now) {
  if (choice === "Tomorrow") return new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1).getTime()
  return now.getTime() + (parseInt(choice) || 1) * 3600000
}

// Cascade

/** The days of each box, from words such as `1, 2, 4`. */
function cadence(text) {
  const days = String(text ?? "").split(/[\s,;]+/).map(Number).filter((day) => Number.isInteger(day) && day > 0 && day <= 3650)
  return days.length ? days : usualCadence
}

/** A whole number of the settings, within its limits. */
function whole(value, usual, least, most) {
  return Number.isFinite(value) ? Math.min(Math.max(Math.floor(value), least), most) : usual
}

/** The word after an answer to one of its sides. Knew It moves the side up a box, and out of the last one it is learned.
 * Forgot moves it to the first. */
function answered(word, side, knew, now, steps) {
  const old = word.cards[side] ?? { box: 1, answers: [] }
  const box = Math.min(old.box, steps.length)
  const answers = [...old.answers, { at: now.toISOString(), knew }]
  const isLearned = knew && box === steps.length
  const next = knew ? Math.min(box + 1, steps.length) : 1
  const card = isLearned ? { box, isLearned, answers } : { box: next, due: dayOf(now, steps[next - 1]), answers }
  const cards = { ...word.cards, [side]: card }
  if (side === "front" && !cards.back && (isLearned || next >= reverseBox)) cards.back = { box: 1, due: dayOf(now, 1), answers: [] }
  return { ...word, cards }
}

/** Whether a word is `new`, `learning` or `learned`. */
function stateOf(word) {
  const { front, back } = word.cards
  if (!front) return "new"
  return front.isLearned && back?.isLearned ? "learned" : "learning"
}

/** The id of a card: its word and the side it shows first. */
function keyOf({ word, side }) {
  return `${word.id}.${side}`
}

/** The cards of the words that wait for their day, the one that waits longest first. */
function waiting(words) {
  return words.flatMap((word) => ["front", "back"].map((side) => ({ word, side, due: word.cards[side]?.due }))).filter(({ due }) => due)
    .sort((one, other) => (one.due < other.due ? -1 : one.due > other.due ? 1 : 0))
}

/** The cards to review now, one for each word: those whose day has come, then as many new words as the day has left. */
function dueCards(words, now, settings) {
  const today = dayOf(now)
  const old = waiting(words).filter(({ due }) => due <= today)
  const started = words.filter(({ cards }) => cards.front?.answers.length && dayOf(new Date(cards.front.answers[0].at)) === today).length
  const left = Math.max(0, whole(settings.fresh, 10, 0, 1000) - started)
  const fresh = words.filter((word) => stateOf(word) === "new").slice(0, left).map((word) => ({ word, side: "front" }))
  return [...old, ...fresh].filter((card, index, all) => all.findIndex(({ word }) => word === card.word) === index)
}

// Words

/** The kept words. Only a missing file holds none, so a fault never leads to a write over them. */
async function read(env) {
  const text = await env.file.read(file).catch((error) => {
    if (error.cause === 1) return ""
    throw error
  })
  return text ? JSON.parse(text).words : []
}

/** The change that runs now. The next one waits for it, so that none is lost. */
let turn = Promise.resolve()

/** Runs an act once each earlier one is done. */
function inTurn(act) {
  const next = turn.then(act)
  turn = next.catch(() => {})
  return next
}

/** Keeps the words. */
async function keep(words, env) {
  await env.file.write(file, { stdin: JSON.stringify({ words }, null, 1) })
}

/** Text on one line, with no space at its ends. */
function clean(text) {
  return String(text ?? "").replace(/\s+/g, " ").trim()
}

/** Whether two texts are the same word, in any case. */
function isSame(one, other) {
  return clean(one).toLowerCase() === clean(other).toLowerCase()
}

/** The word of a deck with this front, if there is one. */
function found(words, deck, front) {
  return words.find((word) => isSame(word.deck, deck) && isSame(word.front, front))
}

/** The words that the lines of a text name, each as `front | back | example`. */
function entries(text) {
  return text.split("\n").map((line, index) => ({ parts: line.split("|").map(clean), number: index + 1 })).filter(({ parts }) => parts.some(Boolean)).map(({ parts, number }) => {
    const [front, back, ...example] = parts
    if (!front || !back) throw new Error(`Line ${number} needs a word and its translation, such as la cuchara | the spoon.`)
    return { front, back, example: example.join(" | ") }
  })
}

/** The deck that a word goes to when it names none: that of the newest word. */
function usualDeck(words) {
  return words.at(-1)?.deck ?? ""
}

/** Adds each entry that its deck does not have, and gives how many it added and skipped. */
function addAll(some, deck, env) {
  return inTurn(async () => {
    const words = await read(env)
    const count = words.length
    const named = clean(deck) || usualDeck(words) || firstDeck
    const home = words.find((word) => isSame(word.deck, named))?.deck ?? named
    for (const { front, back, example } of some) {
      if (found(words, home, front)) continue
      const id = Date.now().toString(36) + Math.random().toString(36).slice(2, 7)
      words.push({ id, deck: home, front: clean(front), back: clean(back), example: clean(example), cards: {} })
    }
    const added = words.length - count
    if (added) await keep(words, env)
    return { added, skipped: some.length - added }
  })
}

/** Changes the words so that the one with the id becomes what `act` gives, or leaves with nothing. */
function changeWord(id, env, act) {
  return inTurn(async () => {
    const words = await read(env)
    const index = words.findIndex((word) => word.id === id)
    if (index < 0) throw new Error(`No word has the id ${id}.`)
    const next = act(words[index], words)
    words.splice(index, 1, ...(next ? [next] : []))
    await keep(words, env)
  })
}

// Review

/** The cards that this open of the panel shows, by their ids, and those of them that show their answer. */
async function session(env) {
  const kept = await env.cache.get("session")
  return kept ? JSON.parse(kept.value) : { cards: [], shown: [] }
}

/** Keeps the session. */
async function keepSession(next, env) {
  await env.cache.set("session", JSON.stringify(next))
}

/** Starts the session of an open, with no card while you put them off. */
async function startSession(words, now, env) {
  const later = Number((await env.cache.get("later"))?.value ?? 0)
  const due = later > now.getTime() ? [] : dueCards(words, now, env.settings).slice(0, whole(env.settings.batch, 5, 1, mostPages))
  const next = { cards: due.map(keyOf), shown: [] }
  await keepSession(next, env)
  return next
}

/** The card with the id, when its word is new or its day has come. */
function cardOf(key, words, now) {
  const at = key.lastIndexOf(".")
  const [id, side] = [key.slice(0, at), key.slice(at + 1)]
  const word = words.find((one) => one.id === id)
  if (!word) return null
  const isDue = word.cards[side] ? word.cards[side].due <= dayOf(now) : side === "front"
  return isDue ? { word, side } : null
}

/** Takes the answer to the card that a press is on, once it shows its answer. */
function answer(input, knew, env) {
  const key = input["openspot.item.data.card"]
  return inTurn(async () => {
    const { cards, shown } = await session(env)
    if (!cards.includes(key) || !shown.includes(key)) return
    const [words, now] = [await read(env), new Date()]
    const card = cardOf(key, words, now)
    if (card) {
      words[words.indexOf(card.word)] = answered(card.word, card.side, knew, now, cadence(env.settings.cadence))
      await keep(words, env)
    }
    await keepSession({ cards: cards.filter((one) => one !== key), shown: shown.filter((one) => one !== key) }, env)
  })
}

// Card

/** The page of a card: its word, then its translation and its example once they show, over its two buttons. */
function face(card, isShown, namesDeck) {
  const { word, side } = card
  const key = keyOf(card)
  const other = side === "front" ? "back" : "front"
  const button = (action, title, shortcut) => ({ button: `${key}.${action}`, title, class: "grow", action, shortcut, close: "false", "data.card": key })
  return { box: key, class: "grow gap-inner", children: [
    { box: `${key}.words`, class: "grow items-center justify-center", children: [
      ...(namesDeck ? [{ text: `${key}.deck`, class: "font-detail text-secondary truncate", value: word.deck }] : []),
      { text: `${key}.word`, class: `font-heading font-semibold text-center text-fit ${isShown || namesDeck ? "truncate" : "line-clamp-2"}`, value: word[side] },
      ...(isShown ? [{ text: `${key}.answer`, class: "font-subheading text-center truncate text-fit", value: word[other] }] : []),
      ...(isShown && word.example ? [{ text: `${key}.example`, class: "font-detail text-secondary text-center truncate", value: word.example }] : []),
    ] },
    { box: `${key}.buttons`, class: "flex-row gap-inner", children: isShown
      ? [button("forgot", "Forgot", "backspace"), button("knew", "Knew It", "cmd+return")]
      : [button("later", "Later", "backspace"), button("reveal", "Show", "cmd+return")] },
  ] }
}

// Sheet

/** The number of decks. */
function deckCount(words) {
  return new Set(words.map(({ deck }) => deck.toLowerCase())).size
}

/** The list of the words, in a group for each state, with the day that each one comes back. */
function wordList(words, now) {
  const next = new Map(waiting(words).reverse().map(({ word, due }) => [word, due]))
  const namesDeck = deckCount(words) > 1
  const parts = groups.map(([state, title]) => {
    const some = words.filter((word) => stateOf(word) === state)
    if (state === "learning") some.sort((one, other) => (next.get(one) < next.get(other) ? -1 : next.get(one) > next.get(other) ? 1 : 0))
    return { state, title, some }
  }).filter(({ some }) => some.length)
  const row = (word) => ({
    item: word.id, title: word.front, selectable: "false",
    detail: [word.back, namesDeck ? word.deck : "", next.has(word) ? dayWords(next.get(word), now) : ""].filter(Boolean).join(" · "),
  })
  return { box: "words", role: "list", recents: "false", new: "add", class: "card:hidden", children: parts.flatMap(({ state, title, some }) => [
    ...(parts.length > 1 ? [{ text: `${state}-title`, class: "font-section", value: `${title} · ${some.length}` }] : []),
    { box: state, children: some.map(row) },
  ]) }
}

/** The sheet before the first word. */
function guide() {
  return { box: "guide", role: "guide", class: "card:hidden", title: "Learn words as you work", children: [
    { item: "add-words", icon: "plus", title: "Add words, or ask your agent" },
    { item: "answer", icon: "rectangle.stack", title: "Answer when you open the panel" },
    { item: "repeat", icon: "arrow.triangle.2.circlepath", title: "See the hard ones more often" },
    { button: "add", class: "bg-accent", title: "Add a Word…", shortcut: "cmd+return", close: "false" },
    { button: "prompt", title: "Copy Prompt for Your Agent" },
  ] }
}

/** The whole answer: the card with a page for each word to review, which takes no room with none, and the sheet. */
function frame(words, { cards, shown }, now) {
  const due = cards.map((key) => cardOf(key, words, now)).filter(Boolean)
  const namesDeck = deckCount(words) > 1
  return [
    { frame: "", class: "gap-inner", ...(due.length ? { rows: "2" } : {}) },
    ...(due.length ? [{ box: "due", role: "stack", class: "grow sheet:hidden", children: due.map((card) => face(card, shown.includes(keyOf(card)), namesDeck)) }] : []),
    ...(words.length ? [wordList(words, now), { button: "prompt", class: "card:hidden", title: "Copy Prompt for Your Agent", icon: "doc.on.doc", scope: "spot" }] : [guide()]),
  ]
}

/** The form of a new word. */
function wordForm(front, deck) {
  return [
    { form: "save", title: "Add a Word" },
    { field: "front", title: "Word", placeholder: "la cuchara", value: front, required: "true" },
    { field: "back", title: "Translation", placeholder: "the spoon", required: "true" },
    { field: "example", title: "Example", placeholder: "Necesito una cuchara." },
    { field: "deck", title: "Deck", placeholder: "Spanish", value: deck },
  ]
}

/** Shows the words to review on the card and all of them in the sheet, and lets the person and an agent add, change and
 * remove words. */
export default {
  async show(input, env) {
    const [words, now] = [await read(env), new Date()]
    const isOpen = input["openspot.event"] === "openspot.panel.open"
    return frame(words, isOpen ? await startSession(words, now, env) : await session(env), now)
  },
  async add(input, env) {
    if (!input.words && !(clean(input.front) && clean(input.back))) return wordForm(clean(input.front), usualDeck(await read(env)))
    return addAll([...(clean(input.front) && clean(input.back) ? [input] : []), ...entries(input.words ?? "")], input.deck, env)
  },
  async save(input, env) {
    const { added } = await addAll([input], input.deck, env)
    if (!added) throw new Error(`You already have ${clean(input.front)}.`)
  },
  async list({ deck }, env) {
    const words = (await read(env)).filter((word) => !clean(deck) || isSame(word.deck, deck))
    return { words: words.map((word) => [word.id, word.deck, word.front, word.back, stateOf(word)].join(" | ")) }
  },
  async change(input, env) {
    await changeWord(input.id, env, (word, words) => {
      const next = { ...word }
      for (const key of ["front", "back", "example", "deck"]) if (input[key] !== undefined && (key === "example" || clean(input[key]))) next[key] = clean(input[key])
      const twin = found(words.filter((one) => one !== word), next.deck, next.front)
      if (twin) throw new Error(`${twin.deck} already has ${next.front}.`)
      return next
    })
  },
  async remove({ id }, env) {
    await changeWord(id, env, () => null)
  },
  async reveal(input, env) {
    const key = input["openspot.item.data.card"]
    await inTurn(async () => {
      const { cards, shown } = await session(env)
      if (cards.includes(key) && !shown.includes(key)) await keepSession({ cards, shown: [...shown, key] }, env)
    })
  },
  async knew(input, env) {
    await answer(input, true, env)
  },
  async forgot(input, env) {
    await answer(input, false, env)
  },
  async later(_, env) {
    await inTurn(async () => {
      await env.cache.set("later", laterEnd(env.settings.later, new Date()))
      await keepSession({ cards: [], shown: [] }, env)
    })
  },
  async prompt(_, env) {
    await env.clipboard.copy(undefined, { stdin: agentPrompt })
    await env.notify("Prompt copied. Paste it into your agent.")
  },
}
