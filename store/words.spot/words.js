/** The file that keeps the words, in the data folder of the spot. */
const file = "words.json"

/** The days until a word comes back from each box, when Review After names none. */
const usualCadence = [1, 2, 4, 8, 16]

/** The box of a front at which its back starts. */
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

// Settings

/** The days of each box, from words such as `1, 2, 4`. */
function cadence(text) {
  const days = String(text ?? "").split(/[\s,;]+/).map(Number).filter((day) => Number.isInteger(day) && day > 0 && day <= 3650)
  return days.length ? days : usualCadence
}

/** A whole number of the settings, within its limits. */
function whole(value, usual, least, most) {
  return Number.isFinite(value) ? Math.min(Math.max(Math.floor(value), least), most) : usual
}

// Texts

/** Text on one line, with no space at its ends. */
function clean(text) {
  return String(text ?? "").replace(/\s+/g, " ").trim()
}

/** Whether two texts are the same, in any case. */
function isSame(one, other) {
  return clean(one).toLowerCase() === clean(other).toLowerCase()
}

/** The words that the lines of a text name, each as `front | back | example`. */
function entries(text) {
  return text.split("\n").map((line, index) => ({ parts: line.split("|").map(clean), number: index + 1 })).filter(({ parts }) => parts.some(Boolean)).map(({ parts, number }) => {
    const [front, back, ...example] = parts
    if (!front || !back) throw new Error(`Line ${number} needs a word and its translation, such as la cuchara | the spoon.`)
    return { front, back, example: example.join(" | ") }
  })
}

// Words

/** One direction of a word, `front` or `back` by the text that it asks, with its box, the day it comes back and its answers. */
class Side {
  constructor(word, name, { box = 1, due, isLearned = false, answers = [] } = {}) {
    Object.assign(this, { word, name, box, due, isLearned, answers })
  }

  /** The id of the side, such as `w1.front`. */
  get key() {
    return `${this.word.id}.${this.name}`
  }

  /** The text that the side asks. */
  get question() {
    return this.word[this.name]
  }

  /** The text that answers it. */
  get answer() {
    return this.word[this.name === "front" ? "back" : "front"]
  }

  /** Whether the side was ever asked, or waits for its day. */
  get isStarted() {
    return Boolean(this.due) || this.isLearned
  }

  /** Whether the side is to review. The front of a new word always is. */
  isDue(now) {
    return this.due ? this.due <= dayOf(now) : this.name === "front" && !this.isStarted
  }

  /** Puts the side in the first box, to come back on a day, or to wait for its start with none. Its answers stay. */
  startOver(due) {
    Object.assign(this, { box: 1, due, isLearned: false })
  }

  /** Takes an answer. Knew It moves the side up a box, and out of the last one it is learned. Forgot moves it to the first. */
  take(knew, now, steps) {
    const box = Math.min(this.box, steps.length)
    this.answers.push({ at: now.toISOString(), knew })
    this.isLearned = knew && box === steps.length
    this.box = knew ? Math.min(box + 1, steps.length) : 1
    this.due = this.isLearned ? undefined : dayOf(now, steps[this.box - 1])
  }

  toJSON() {
    const { box, due, isLearned, answers } = this
    return { box, due, isLearned, answers }
  }
}

/** A word of a deck with its translation, and a side for each direction. */
class Word {
  constructor({ id, deck, front, back, example = "", sides = {} }) {
    Object.assign(this, { id, deck, front, back, example })
    this.sides = { front: new Side(this, "front", sides.front), back: new Side(this, "back", sides.back) }
  }

  /** Whether the word is `new`, `learning` or `learned`. */
  get state() {
    const { front, back } = this.sides
    if (!front.isStarted) return "new"
    return front.isLearned && back.isLearned ? "learned" : "learning"
  }

  /** The first day that a side comes back, if one waits. */
  get due() {
    return Object.values(this.sides).map(({ due }) => due).filter(Boolean).sort()[0]
  }

  /** Takes an answer to a side. The back starts the day after the front reaches its box, or is learned. */
  take(side, knew, now, steps) {
    const { front, back } = this.sides
    side.take(knew, now, steps)
    if (side === front && !back.isStarted && (front.isLearned || front.box >= reverseBox)) back.startOver(dayOf(now, 1))
  }

  /** Starts the word over today, with its answers kept. */
  startOver(now) {
    this.sides.front.startOver(dayOf(now))
    this.sides.back.startOver()
  }
}

/** Every word of the person, in the order they were added. */
class Book {
  constructor(words) {
    this.words = words.map((word) => new Word(word))
  }

  /** The kept book. Only a missing file holds no words, so a fault never leads to a write over them. */
  static async read(env) {
    const text = await env.file.read(file).catch((error) => {
      if (error.cause === 1) return ""
      throw error
    })
    return new Book(text ? JSON.parse(text).words : [])
  }

  /** Keeps the book as `act` leaves it, and gives back what `act` gave. */
  static change(env, act) {
    return inTurn(async () => {
      const book = await Book.read(env)
      const result = act(book)
      await book.keep(env)
      return result
    })
  }

  async keep(env) {
    await env.file.write(file, { stdin: JSON.stringify({ words: this.words }, null, 1) })
  }

  /** The decks by name, each once in any case, the oldest first. */
  get decks() {
    return this.words.map(({ deck }) => deck).filter((deck, index, all) => all.findIndex((one) => isSame(one, deck)) === index)
  }

  /** The deck that a word goes to when it names none: that of the newest word. */
  get usualDeck() {
    return this.words.at(-1)?.deck
  }

  /** The name of a deck as the book spells it, or as given when it is new. */
  spelled(deck) {
    return this.decks.find((one) => isSame(one, deck)) ?? clean(deck)
  }

  /** The words of a deck, or every word with none. */
  wordsOf(deck) {
    return deck ? this.words.filter((word) => isSame(word.deck, deck)) : this.words
  }

  /** The word with the id. */
  word(id) {
    const word = this.words.find((one) => one.id === id)
    if (!word) throw new Error(id ? `No word has the id ${id}.` : "Give the id of the word, which list gives.")
    return word
  }

  /** The side with the key, if its word is still here. */
  side(key) {
    const at = key.lastIndexOf(".")
    return this.words.find(({ id }) => id === key.slice(0, at))?.sides[key.slice(at + 1)]
  }

  /** Adds each entry that the deck does not have, and gives how many it added and skipped. */
  add(some, deck) {
    const home = this.spelled(clean(deck) || this.usualDeck || firstDeck)
    const count = this.words.length
    for (const { front, back, example } of some) {
      if (this.wordsOf(home).some((word) => isSame(word.front, front))) continue
      const id = Date.now().toString(36) + Math.random().toString(36).slice(2, 7)
      this.words.push(new Word({ id, deck: home, front: clean(front), back: clean(back), example: clean(example) }))
    }
    const added = this.words.length - count
    return { added, skipped: some.length - added }
  }

  /** Changes the texts of a word that are given, and keeps its progress. */
  change(id, { front, back, example, deck }) {
    const word = this.word(id)
    const others = new Book(this.words.filter((one) => one !== word))
    const next = { front: clean(front) || word.front, back: clean(back) || word.back, example: example === undefined ? word.example : clean(example), deck: others.spelled(clean(deck) || word.deck) }
    if (others.wordsOf(next.deck).some((one) => isSame(one.front, next.front))) throw new Error(`${next.deck} already has ${next.front}.`)
    Object.assign(word, next)
  }

  /** Removes a word and its progress. */
  remove(id) {
    this.words.splice(this.words.indexOf(this.word(id)), 1)
  }

  /** The sides to review now, one for each word: those whose day has come, the longest wait first, then as many new words as
   * the day has left. */
  due(now, settings) {
    const old = this.words.flatMap(({ sides }) => [sides.front, sides.back]).filter((side) => side.due && side.isDue(now)).sort(byDue)
    const started = this.words.filter(({ sides }) => sides.front.answers.length && dayOf(new Date(sides.front.answers[0].at)) === dayOf(now)).length
    const left = Math.max(0, whole(settings.fresh, 10, 0, 1000) - started)
    const fresh = this.words.filter(({ state }) => state === "new").slice(0, left).map(({ sides }) => sides.front)
    return [...old, ...fresh].filter((side, index, all) => all.findIndex(({ word }) => word === side.word) === index)
  }
}

/** The order of two words or sides by the day they come back. */
function byDue(one, other) {
  return one.due < other.due ? -1 : one.due > other.due ? 1 : 0
}

/** The change that runs now. The next one waits for it, so that none is lost. */
let turn = Promise.resolve()

/** Runs an act once each earlier one is done. */
function inTurn(act) {
  const next = turn.then(act)
  turn = next.catch(() => {})
  return next
}

// Review

/** What this open of the panel asks: the key of each side, and whether it shows its answer. */
class Session {
  constructor(asks = []) {
    this.asks = asks
  }

  static async read(env) {
    return new Session(JSON.parse((await env.cache.get("session"))?.value || "[]"))
  }

  /** Keeps the session as `act` leaves it. */
  static change(env, act) {
    return inTurn(async () => {
      const session = await Session.read(env)
      await act(session)
      await session.keep(env)
    })
  }

  /** The session of an open, with nothing to ask while you put it off. */
  static async start(book, now, env) {
    const later = Number((await env.cache.get("later"))?.value ?? 0)
    const due = later > now.getTime() ? [] : book.due(now, env.settings).slice(0, whole(env.settings.batch, 5, 1, mostPages))
    const session = new Session(due.map(({ key }) => ({ key, isShown: false })))
    await session.keep(env)
    return session
  }

  async keep(env) {
    await env.cache.set("session", JSON.stringify(this.asks))
  }

  /** The ask of a side, if the session still has it. */
  ask(key) {
    return this.asks.find((ask) => ask.key === key)
  }

  /** The sides that are still to review, each with whether it shows its answer. */
  pages(book, now) {
    return this.asks.map(({ key, isShown }) => ({ side: book.side(key), isShown })).filter(({ side }) => side?.isDue(now))
  }
}

/** Takes the answer to the side that a press is on, once it shows its answer. */
function answer(input, knew, env) {
  const key = input["openspot.item.data.side"]
  return Session.change(env, async (session) => {
    if (!session.ask(key)?.isShown) return
    const [book, now] = [await Book.read(env), new Date()]
    const side = book.side(key)
    if (side?.isDue(now)) {
      side.word.take(side, knew, now, cadence(env.settings.cadence))
      await book.keep(env)
    }
    session.asks = session.asks.filter((ask) => ask.key !== key)
  })
}

// Card

/** The page of a side: its question, then its answer and an example once they show, over its two buttons. */
function sidePage({ side, isShown }, namesDeck) {
  const { key, word } = side
  const button = (action, title, shortcut) => ({ button: `${key}.${action}`, title, class: "grow", action, shortcut, close: "false", "data.side": key })
  return { box: key, class: "grow gap-inner", children: [
    { box: `${key}.words`, class: "grow items-center justify-center", children: [
      ...(namesDeck ? [{ text: `${key}.deck`, class: "font-detail text-secondary truncate", value: word.deck }] : []),
      { text: `${key}.word`, class: `font-heading font-semibold text-center text-fit ${isShown || namesDeck ? "truncate" : "line-clamp-2"}`, value: side.question },
      ...(isShown ? [{ text: `${key}.answer`, class: "font-subheading text-center truncate text-fit", value: side.answer }] : []),
      ...(isShown && word.example ? [{ text: `${key}.example`, class: "font-detail text-secondary text-center truncate", value: word.example }] : []),
    ] },
    { box: `${key}.buttons`, class: "flex-row gap-inner", children: isShown
      ? [button("forgot", "Forgot", "backspace"), button("knew", "Knew It", "cmd+return")]
      : [button("later", "Later", "backspace"), button("reveal", "Show", "cmd+return")] },
  ] }
}

// Sheet

/** The value of a deck in a menu, apart from the menu's own choices. */
function deckValue(deck) {
  return `deck:${deck}`
}

/** The decks as the options of a menu. */
function deckOptions(book) {
  return book.decks.map((deck, index) => ({ option: `deck-${index}`, title: deck, value: deckValue(deck) }))
}

/** The deck that the menu over the list shows, or nothing for all of them. */
async function filterDeck(book, env) {
  const value = (await env.cache.get("filter"))?.value
  return book.decks.length > 1 ? book.decks.find((deck) => deckValue(deck) === value) : undefined
}

/** The menu over the list, which shows one deck or all of them. */
function deckMenu(book, deck) {
  return { field: "filter", type: "choice", class: "card:hidden self-start", value: deck ? deckValue(deck) : "all", children: [
    { option: "all", title: "All Decks" }, ...deckOptions(book),
  ] }
}

/** The list of the words, in a group for each state, with the day that each one comes back. */
function wordList(words, namesDeck, now) {
  const parts = groups.map(([state, title]) => {
    const some = words.filter((word) => word.state === state)
    return { state, title, some: state === "learning" ? some.sort(byDue) : some }
  }).filter(({ some }) => some.length)
  const row = (word) => ({
    item: word.id, title: word.front, close: "false", hides: word.state === "new" ? ["restart"] : [],
    detail: [word.back, namesDeck ? word.deck : "", word.due ? dayWords(word.due, now) : ""].filter(Boolean).join(" · "),
  })
  return { box: "words", role: "list", recents: "false", new: "add", class: "card:hidden", children: [
    ...parts.flatMap(({ state, title, some }) => [
      ...(parts.length > 1 ? [{ text: `${state}-title`, class: "font-section", value: `${title} · ${some.length}` }] : []),
      { box: state, children: some.map(row) },
    ]),
    { button: "press", title: "Edit", close: "false" },
    { button: "restart", title: "Start Over", icon: "arrow.counterclockwise", confirm: "Starting the word over.", close: "false" },
    { button: "remove", title: "Remove", icon: "trash", shortcut: "cmd+backspace", confirm: "Removing the word.", close: "false" },
  ] }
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

/** The whole answer: the card with a page for each side to review, which takes no room with none, and the sheet with the
 * list of a deck, or of every word with none. */
function frame(book, session, now, deck) {
  const pages = session.pages(book, now)
  const hasDecks = book.decks.length > 1
  return [
    { frame: "", class: "gap-inner", ...(pages.length ? { rows: "2" } : {}) },
    ...(pages.length ? [{ box: "due", role: "stack", class: "grow sheet:hidden", children: pages.map((page) => sidePage(page, hasDecks)) }] : []),
    ...(hasDecks ? [deckMenu(book, deck)] : []),
    ...(book.words.length ? [wordList(book.wordsOf(deck), hasDecks && !deck, now), { button: "prompt", class: "card:hidden", title: "Copy Prompt for Your Agent", icon: "doc.on.doc", scope: "spot" }] : [guide()]),
  ]
}

// Form

/** The form of a word, for a new one and an edit alike. Its deck is a menu once there is one. */
function wordForm(action, title, book, { front, back, example, deck }) {
  return [
    { form: action, title },
    { field: "front", title: "Word", placeholder: "la cuchara", value: front, required: "true" },
    { field: "back", title: "Translation", placeholder: "the spoon", value: back, required: "true" },
    { field: "example", title: "Example", placeholder: "Necesito una cuchara.", value: example },
    book.words.length
      ? { field: "into", title: "Deck", type: "choice", value: deckValue(deck), children: [...deckOptions(book), { option: "new", title: "New Deck…", icon: "plus" }] }
      : { field: "named", title: "Deck", placeholder: "Spanish" },
  ]
}

/** The form that asks for the name of a new deck, while the texts of the word wait. */
async function deckForm(action, { front, back, example }, env) {
  await env.cache.set("draft", JSON.stringify({ front, back, example }))
  return [{ form: action, title: "New Deck" }, { field: "named", title: "Name", placeholder: "Spanish", required: "true" }]
}

/** The texts and the deck that a sent form or an agent gives. The name of a new deck comes alone, after the texts. */
async function given(input, env) {
  const { front, back, example } = input.named && input.front === undefined ? JSON.parse((await env.cache.get("draft"))?.value || "{}") : input
  return { front, back, example, deck: input.named ?? input.into?.replace(/^deck:/, "") ?? input.deck }
}

/** The id of the word that an agent names, or that a press is on. */
function idOf(input) {
  return input.id ?? input["openspot.item"]
}

/** Shows the words to review on the card and all of them in the sheet, and lets the person and an agent add, change and
 * remove words. */
export default {
  async show(input, env) {
    const [book, now] = [await Book.read(env), new Date()]
    const isOpen = input["openspot.event"] === "openspot.panel.open"
    return frame(book, isOpen ? await Session.start(book, now, env) : await Session.read(env), now, await filterDeck(book, env))
  },
  async add(input, env) {
    const [front, isWhole] = [clean(input.front), clean(input.front) && clean(input.back)]
    if (!input.words && !isWhole) {
      const book = await Book.read(env)
      return wordForm("save", "Add a Word", book, { front, deck: (await filterDeck(book, env)) ?? book.usualDeck })
    }
    const some = [...(isWhole ? [input] : []), ...entries(input.words ?? "")]
    return Book.change(env, (book) => book.add(some, input.deck))
  },
  async save(input, env) {
    if (input.into === "new") return deckForm("save", input, env)
    const word = await given(input, env)
    const { added } = await Book.change(env, (book) => book.add([word], word.deck))
    if (!added) throw new Error(`You already have ${clean(word.front)}.`)
  },
  async press(input, env) {
    const book = await Book.read(env)
    return wordForm("change", "Edit Word", book, book.word(idOf(input)))
  },
  async change(input, env) {
    if (input.into === "new") return deckForm("change", input, env)
    const texts = await given(input, env)
    await Book.change(env, (book) => book.change(idOf(input), texts))
  },
  async restart(input, env) {
    await Book.change(env, (book) => book.word(idOf(input)).startOver(new Date()))
  },
  async remove(input, env) {
    await Book.change(env, (book) => book.remove(idOf(input)))
  },
  async list({ deck }, env) {
    const words = (await Book.read(env)).wordsOf(clean(deck))
    return { words: words.map((word) => [word.id, word.deck, word.front, word.back, word.state].join(" | ")) }
  },
  async filter(input, env) {
    await env.cache.set("filter", input["openspot.value"])
  },
  async reveal(input, env) {
    await Session.change(env, (session) => {
      const ask = session.ask(input["openspot.item.data.side"])
      if (ask) ask.isShown = true
    })
  },
  async knew(input, env) {
    await answer(input, true, env)
  },
  async forgot(input, env) {
    await answer(input, false, env)
  },
  async later(_, env) {
    await Session.change(env, async (session) => {
      await env.cache.set("later", laterEnd(env.settings.later, new Date()))
      session.asks = []
    })
  },
  async prompt(_, env) {
    await env.clipboard.copy(undefined, { stdin: agentPrompt })
    await env.notify("Prompt copied. Paste it into your agent.")
  },
}
