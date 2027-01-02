import { afterEach, describe, expect, it, vi } from 'vitest'
import { configOf } from '../src/build/server-toml.ts'
import type { SpotFolder } from '../src/build/spot-folder.ts'
import type { Config } from '../src/config.ts'
import { EMAIL } from '../src/entities/entity.ts'
import type { Env } from '../src/env.ts'
import { id, value } from '../src/frame/blocks.ts'
import { Frame } from '../src/frame/frame.ts'
import { server } from '../src/server.ts'
import type { Handlers, Served } from '../src/spots/spot.ts'
import { SpotToml } from '../src/spots/spot-toml.ts'

const FACTS = 'takes = ["customer"]\noffers = ["facts"]\ninputs.customer = { type = "text", required = true }\n'
const ACTS = 'takes = ["customer"]\noffers = ["actions"]\n'
const TOMLS = {
  customers: `title = "Customers"\nicon = "person"\n[on]\nsearch = true\n"openspot.parts" = true\n[actions.delete]\ntitle = "Delete"\ndestructive = true\n${ACTS}`,
  orders: `title = "Orders"\nicon = "bag"\n[actions.mine]\n${FACTS}[actions.today]\n[actions.refund]\ninputs.amount = "number"\n[actions.refund-last]\ntitle = "Refund Last"\n${ACTS}inputs.amount = "number"\n`,
  stripe: `title = "Stripe"\n[actions.plans]\n${FACTS}[actions.cancel-all]\ntitle = "Cancel All"\nconfirm = "Cancelling all."\n${ACTS}`,
  morning: 'title = "Morning"\n',
}
const SHEET = [{ item: 'since', title: 'Since May' }, { box: 'orders', from: 'orders.mine' }, { box: 'rest', from: 'customer' }]

afterEach(() => vi.useRealTimers())

/** A server of a spot that shows customers and of others that know them, where anyone may do what `can` says, and what its spots were asked. */
function shop({ can = ['customers', 'orders', 'stripe', 'morning'], stripe = () => [{ item: 'pro', title: 'Pro' }], sheet = SHEET, morning = [] }: { can?: string[]; stripe?: () => unknown; sheet?: object[]; morning?: object[] } = {}) {
  const asked: [string, Record<string, unknown>][] = []
  const hears = (name: string, answer: (input: Record<string, unknown>) => unknown) => (input: Record<string, unknown>) => {
    asked.push([name, input])
    return answer(input)
  }
  const form = (name: string) => hears(name, ({ amount }) => (amount === undefined ? [{ form: name, title: 'Refund' }, { field: 'amount', type: 'number' }, { button: name, title: 'Refund' }] : undefined))
  const handlers: Record<keyof typeof TOMLS, Handlers> = {
    customers: {
      show: hears('customers.show', ({ 'openspot.route': route }) => (route
        ? [{ frame: '', title: route === 'alice@example.com' ? 'Alice' : route, 'entity.customer': route }, ...sheet]
        : [{ frame: '' }, { item: '7', title: 'Alice', 'entity.customer': 'Alice@Example.com' }, { item: 'none', title: 'Nobody' }])),
      'openspot.sheet.text': ({ 'openspot.route': route }) => [{ frame: '', 'entity.customer': route }, ...sheet],
      search: () => [],
      delete: hears('delete', () => undefined),
    },
    orders: {
      show: hears('orders.show', ({ 'openspot.route': route }) => (route ? [{ frame: '', title: `Order ${route}`, 'entity.customer': 'alice@example.com' }, { button: 'refund', title: 'Refund', scope: 'spot' }] : [{ frame: '' }, { item: '1', title: '#1', 'entity.customer': 'alice@example.com' }, { item: '2', title: '#2' }])),
      mine: ({ customer }) => (customer === 'alice@example.com' ? [{ item: '1', title: '#1', action: 'route push 1' }, { box: 'loop', from: 'stripe.plans' }, { button: 'refund', title: 'Refund', scope: 'item' }] : []),
      today: () => [{ item: '9', title: '#9' }],
      refund: form('refund'),
      'refund-last': form('refund-last'),
    },
    stripe: { plans: stripe, 'cancel-all': hears('cancel-all', () => undefined) },
    morning: { show: () => [{ frame: '' }, ...morning] },
  }
  const served = Object.fromEntries(Object.entries(TOMLS).map(([name, toml]): [string, Served] => {
    const { title = name, icon, actions, hears: events } = new SpotToml(toml)
    return [name, { handlers: handlers[name as keyof typeof TOMLS], inputs: Object.fromEntries(Object.entries(actions).map(([action, { inputs }]) => [action, inputs])), settings: {}, bindings: {}, toml, title, icon, isSearched: events.includes('search') }]
  }))
  const config: Config = { members: {}, roles: { anyone: { members: [], can } }, settings: {}, entities: { customer: { key: EMAIL, isLoose: true, open: 'customers' } } }
  const worker = server({ config, served })
  const call = async (spot: string, word: string, input: Record<string, string | string[]> = {}) => {
    const body = [`arg=${word}`, ...Object.entries(input).flatMap(([key, each]) => [each].flat().map((one) => `input.${key}=${one}`))].join('\n')
    return worker.fetch(new Request(`http://localhost/spots/${spot}`, { method: 'POST', body }), {} as Env)
  }
  return {
    asked, call,
    text: async (path: string) => (await worker.fetch(new Request(`http://localhost${path}`), {} as Env)).text(),
    frame: async (spot: string, word: string, input: Record<string, string> = {}) => new Frame(await (await call(spot, word, input)).text()),
  }
}

const ALICE = { 'openspot.route': 'alice@example.com' }
const KEY = { 'openspot.item.data.entity.customer': 'alice@example.com' }
const rowsOf = (frame: Frame) => frame.tree.rows.map(({ block }) => `${value(block, 'variant') === 'heading' ? '# ' : ''}${value(block, 'title')}`)
const there = <T>(one: T | undefined): T => {
  if (one === undefined) throw new Error('It is not in the frame.')
  return one
}
const row = (frame: Frame, name: string) => there(frame.tree.rows.find(({ block }) => value(block, 'title') === name)).block
const root = (frame: Frame) => there(frame.tree.root)
const offers = (frame: Frame, name: string) => frame.menu.ofItem(row(frame, name)).map(id)

describe('a sheet with sections of other spots', () => {
  it('has the rows of each under a heading that opens that spot, one that it names and then each other that knows its entity', async () => {
    const frame = await shop().frame('customers', 'show', ALICE)
    expect(rowsOf(frame)).toEqual(['Since May', '# Orders', '#1', '# Stripe', 'Pro'])
    expect(value(row(frame, 'Orders'), 'icon')).toBe('bag')
    expect(value(row(frame, 'Orders'), 'action')).toBe('route push "~orders/" --title "Orders" --query "alice@example.com"')
    expect(value(row(frame, 'Stripe'), 'selectable')).toBe('false')
    expect(value(row(frame, '#1'), 'action')).toBe('route push "~orders/1"')
  })

  it('offers on a row only what its own spot does, and at its foot what every spot does with its entity', async () => {
    const frame = await shop().frame('customers', 'show', ALICE)
    expect(['Since May', 'Orders', '#1', 'Pro'].map((name) => offers(frame, name))).toEqual([[], [], ['orders--refund'], []])
    expect(frame.footButtons.map(id)).toEqual(['orders--refund-last', 'stripe--cancel-all', 'customers--delete'])
  })

  it('leaves out the other spots when it asks only for one', async () => {
    expect(rowsOf(await shop({ sheet: [{ box: 'orders', from: 'orders.mine', title: 'Bought' }] }).frame('customers', 'show', ALICE))).toEqual(['# Bought', '#1'])
  })

  it('takes an action that is about no entity, and puts its rows in the list that the sheet has', async () => {
    const frame = await shop({ morning: [{ box: 'day', role: 'list' }, { item: 'hello', parent: 'day', title: 'Hello' }, { box: 'orders', from: 'orders.today' }] }).frame('morning', 'show')
    expect(rowsOf(frame)).toEqual(['Hello', '# Orders', '#9'])
    expect([...frame.tree.nodes.values()].filter(({ kind }) => kind === 'items').map((each) => each.id)).toEqual(['day'])
  })

  it.each([['orders.none', 'This server has no action orders.none.'], ['customer', 'from = customer needs entity.customer on the frame of the sheet.']])('says what is wrong with from = %s', async (from, why) => {
    const frame = await shop({ morning: [{ box: 'bad', from }] }).frame('morning', 'show')
    expect(value(row(frame, 'bad didn’t answer'), 'detail')).toBe(why)
  })

  it('shows and does only what the roles of the caller allow', async () => {
    const { frame, call, asked } = shop({ can: ['customers.show', 'orders.mine'] })
    const page = await frame('customers', 'show', ALICE)
    expect(rowsOf(page)).toEqual(['Since May', '# Orders', '#1'])
    expect(value(row(page, 'Orders'), 'action')).toBeUndefined()
    expect(page.menu.ofSpot).toEqual([])
    expect((await call('customers', 'orders--refund-last', KEY)).status).toBe(403)
    expect((await call('customers', 'customers--delete', KEY)).status).toBe(403)
    expect((await call('customers', 'stripe--cancel-all', KEY)).status).toBe(404)
    expect((await call('customers', 'show', { 'openspot.route': '~stripe/' })).status).toBe(404)
    expect(asked.map(([name]) => name)).toEqual(['customers.show'])
  })

  it('says which spot failed, and shows the others', async () => {
    const frame = await shop({ stripe: () => { throw Object.assign(new Error('Stripe is away.'), { status: 502 }) } }).frame('customers', 'show', ALICE)
    expect(rowsOf(frame)).toEqual(['Since May', '# Orders', '#1', '# Stripe', 'Stripe didn’t answer'])
  })

  it('keeps the place of a section that has nothing, but not in a search', async () => {
    const { frame } = shop({ stripe: () => [] })
    const page = await frame('customers', 'show', ALICE)
    expect(rowsOf(page)).toEqual(['Since May', '# Orders', '#1', '# Stripe', 'Nothing here'])
    expect(value(row(page, 'Nothing here'), 'selectable')).toBe('false')
    expect(rowsOf(await frame('customers', 'openspot.sheet.text', { ...ALICE, 'openspot.value': '#1' }))).toEqual(['Since May', '# Orders', '#1'])
  })

  it('finds the rows of a section by each word and by their keywords, as any search does', async () => {
    const { frame } = shop({ stripe: () => [{ item: 'pro', title: 'Pro plan', detail: 'Renews in May', keywords: 'subscription' }, { item: 'max', title: 'Max' }] })
    const found = async (text: string) => rowsOf(await frame('customers', 'openspot.sheet.text', { ...ALICE, 'openspot.value': text }))
    expect(await found('may pro')).toEqual(['Since May', '# Stripe', 'Pro plan'])
    expect(await found('Subscription')).toEqual(['Since May', '# Stripe', 'Pro plan'])
  })

  it('says why in the place of a section that prints no rows but something else', async () => {
    const page = (stripe: () => unknown) => shop({ stripe }).frame('customers', 'show', ALICE)
    const text = await page(() => [{ text: 'plan', value: 'Pro' }])
    expect(rowsOf(text).slice(-2)).toEqual(['# Stripe', 'Stripe can’t show here'])
    expect(value(row(text, 'Stripe can’t show here'), 'detail')).toBe('A section shows only items, and stripe.plans prints text.')
    const failed = await page(() => [{ error: 'No key.' }])
    expect(value(row(failed, 'Stripe didn’t answer'), 'detail')).toBe('No key.')
  })

  it('comes first without its slow sections when the caller asks for it in parts, and asks each spot once', async () => {
    let plans = 0
    const { frame, call, asked } = shop({ stripe: () => ++plans && new Promise((resolve) => setTimeout(() => resolve([{ item: 'pro', title: 'Pro' }]), 1500)) })
    const [first, last] = (await (await call('customers', 'show', { ...ALICE, 'openspot.parts': 'true' })).text()).split('\n---\n').map((text) => new Frame(text))
    expect(rowsOf(first)).toEqual(['Since May', '# Orders', '#1', '# Stripe', 'Loading…'])
    expect(first.footButtons).toHaveLength(3)
    expect(rowsOf(last)).toEqual(['Since May', '# Orders', '#1', '# Stripe', 'Pro'])
    expect(plans).toBe(1)
    expect(asked).toEqual([['customers.show', ALICE]])
    expect(rowsOf(await frame('customers', 'show', ALICE)).at(-1)).toBe('Pro')
  })
})

describe('a press on what another spot lent', () => {
  it('runs in its own spot, by the names that the spot knows, and asks its form first', async () => {
    const { frame, call, asked } = shop()
    const form = id(root(await frame('customers', 'orders--refund', { ...ALICE, 'openspot.item': 'orders--1' })))
    expect(form).toBe('orders--refund')
    await call('customers', form, { ...ALICE, 'openspot.item': 'orders--1', amount: '20' })
    expect(asked.at(-1)).toEqual(['refund', { 'openspot.item': '1', amount: 20 }])
    await call('customers', form, { 'openspot.items': ['orders--1', 'orders--2'], amount: '3' })
    expect(asked.at(-1)).toEqual(['refund', { 'openspot.items': ['1', '2'], amount: 3 }])
  })

  it.each(['alice@example.com', 'al--ice@example.com'])('keeps %s, which the button was about, in the form that it opens', async (key) => {
    const { frame, call, asked } = shop()
    const form = await frame('customers', 'orders--refund-last', { 'openspot.item.data.entity.customer': key })
    const name = id(root(form))
    expect(form.tree.nodes.get(name)?.kind).toBe('button')
    await call('customers', name, { amount: '5' })
    expect(asked.at(-1)).toEqual(['refund-last', { customer: key, amount: 5 }])
  })

  it('searches a spot that has no search of its own by what its rows say, and by the key of what they are about', async () => {
    const found = async (text: string) => rowsOf(await shop().frame('customers', 'openspot.sheet.text', { 'openspot.route': '~orders/', 'openspot.value': text }))
    expect([await found('alice@example.com'), await found('#2'), await found('nobody')]).toEqual([['#1'], ['#2'], []])
  })

  it('opens a sheet of that spot in place, whose actions still run there', async () => {
    const { frame, call, asked } = shop()
    const order = await frame('customers', 'show', { 'openspot.route': '~orders/1' })
    expect(value(root(order), 'title')).toBe('Order 1')
    expect(value(root(order), 'icon')).toBe('bag')
    expect(value(root(await frame('customers', 'show', { 'openspot.route': '~orders/' })), 'title')).toBe('Orders')
    expect(order.menu.ofSpot.map(id)).toEqual(['orders--refund', 'orders--refund-last', 'stripe--cancel-all', 'customers--delete'])
    await call('customers', 'orders--refund', { 'openspot.route': '~orders/1', amount: '5' })
    expect(asked.at(-1)?.[1]).toEqual({ 'openspot.route': '1', amount: 5 })
  })
})

describe('a row about an entity', () => {
  it('opens it in the spot that lists it, and offers there what every spot does with it', async () => {
    const frame = await shop().frame('customers', 'show')
    expect(value(row(frame, 'Alice'), 'action')).toBe('route push "alice@example.com" --title "Alice"')
    expect(offers(frame, 'Alice')).toEqual(['orders--refund-last', 'stripe--cancel-all', 'customers--delete'])
    expect(offers(frame, 'Nobody')).toEqual([])
  })

  it('opens it from any other spot, with its sections, and waits by the words of the action', async () => {
    const { frame, call, asked } = shop()
    const orders = await frame('orders', 'show')
    expect(offers(orders, '#1')).toEqual(['customers--open', 'orders--refund-last', 'stripe--cancel-all', 'customers--delete'])
    expect(offers(orders, '#2')).toEqual([])
    const [open, , cancel] = orders.menu.ofItem(row(orders, '#1'))
    expect(value(open, 'action')).toBe('route push "~customers/{data.entity.customer}"')
    expect(value(cancel, 'confirm')).toBe('Cancelling all.')
    await call('orders', 'stripe--cancel-all', { 'openspot.item': '1', ...KEY })
    expect(asked.at(-1)).toEqual(['cancel-all', expect.objectContaining({ customer: 'alice@example.com' })])
    const page = await frame('orders', 'show', { 'openspot.route': '~customers/alice%40example.com' })
    expect(rowsOf(page)).toEqual(['Since May', '# Orders', '#1', '# Stripe', 'Pro'])
    expect(value(row(page, '#1'), 'action')).toBe('route push "~orders/1"')
  })

  it('opens none where the caller may not see the spot that shows it', async () => {
    expect(offers(await shop({ can: ['orders'] }).frame('orders', 'show'), '#1')).toEqual(['orders--refund-last'])
  })

  it.each(['al~ice@example.com', 'a/b@example.com'])('opens for the key %s', async (key) => {
    const page = await shop().frame('orders', 'show', { 'openspot.route': `~customers/${encodeURIComponent(key)}` })
    expect(value(root(page), 'title')).toBe(key)
  })

  it('is what a person finds who types its key in the search of the board', async () => {
    const { frame } = shop()
    expect(value((await frame('customers', 'search', { 'openspot.query': ' New@Person.io ' })).tree.rows[0].block, 'action')).toContain('"new@person.io"')
    expect((await frame('customers', 'search', { 'openspot.query': 'new' })).tree.rows).toEqual([])
  })
})

describe('the board', () => {
  it('has each spot that shows something itself, and none that only others show', async () => {
    const listed = await shop().text('/spots')
    expect([...listed.matchAll(/^item=(.*)$/gm)].map(([, name]) => name)).toEqual(['customers', 'orders', 'morning'])
  })
})

describe('the spot.toml of a spot with sections', () => {
  it('has what each lent action takes, each input on a line of its own, as the app reads it', async () => {
    const { text } = shop()
    expect(await text('/spots/customers/spot.toml')).toContain('[actions."orders--refund"]\nclose = false\ninputs."amount" = { type = "number" }\n')
    expect(await text('/spots/orders/spot.toml')).not.toContain('--')
  })
})

describe('a page that is asked for again', () => {
  it('keeps the slow part that it shows until that comes, with no word that it loads', () => {
    const shown = new Frame('frame=\n\nbox=parts\nrole=list\n\nitem=a\nparent=parts\ntitle=Paid\nhides=cancel\n\nitem=b\nparent=parts\ntitle=Pro\n')
    const next = shown.refreshed('frame=\n\nbox=parts\nrole=list\n\nitem=a\nparent=parts\ntitle=Refunded\n\nitem=said\nparent=parts\ntitle=Loading…\nloading=true\n\nbutton=cancel\ntitle=Cancel\nscope=item\n')
    expect(rowsOf(next)).toEqual(['Refunded', 'Pro'])
    expect(offers(next, 'Refunded')).toEqual([])
  })
})

describe('[entities] of server.toml', () => {
  const spots = { customers: { settings: {} } as SpotFolder }
  it('takes an email or a pattern as the key, and the spot that opens one', () => {
    expect(configOf({ entities: { customer: { key: 'email', open: 'customers' }, order: { key: { pattern: '#\\d+' } } } }, spots).entities).toEqual({
      customer: { key: EMAIL, isLoose: true, open: 'customers' }, order: { key: '#\\d+' },
    })
  })
  it.each([
    [{ customers: { key: 'email' } }, 'has the name of a spot'],
    [{ customer: { key: 'email', open: 'none' } }, 'names no spot'],
    [{ customer: { key: 'email', list: 'customers' } }, 'takes key, open'],
    [{ customer: {} }, 'is not "email" or'],
    [{ customer: { key: { pattern: '(' } } }, 'no regular expression'],
    [{ 'a--b': { key: 'email' } }, 'lowercase letters'],
  ])('refuses %j', (entities, why) => expect(() => configOf({ entities }, spots)).toThrow(why))
})
