import { afterEach, describe, expect, it, vi } from 'vitest'
import { configOf } from '../src/build/server-toml.ts'
import type { SpotFolder } from '../src/build/spot-folder.ts'
import type { Config } from '../src/config.ts'
import { EMAIL } from '../src/entities/entity.ts'
import type { Env } from '../src/env.ts'
import { Frame } from '../src/frame/frame.ts'
import { id, value } from '../src/frame/blocks.ts'
import { server } from '../src/server.ts'
import type { Handlers, Served } from '../src/spots/spot.ts'
import { SpotToml } from '../src/spots/spot-toml.ts'

const FACTS = 'takes = ["customer"]\noffers = ["facts"]\ninputs.customer = { type = "text", required = true }\n'
const ACTS = 'takes = ["customer"]\noffers = ["actions"]\n'
const TOMLS = {
  accounts: `title = "Accounts"\n[actions.account]\n${FACTS}[actions.delete]\ntitle = "Delete"\ndestructive = true\n${ACTS}`,
  orders: `title = "Orders"\n[actions.mine]\n${FACTS}[actions.refund]\ninputs.amount = "number"\n`,
  stripe: `title = "Stripe"\n[actions.plans]\n${FACTS}[actions.cancel-all]\ntitle = "Cancel All"\nconfirm = "Cancelling all."\n${ACTS}`,
}

afterEach(() => vi.useRealTimers())

/** A server of three spots that know customers, where anyone may do what `can` says, and what its spots were asked. */
function shop(can: string[], stripe: () => unknown = () => [{ item: 'pro', title: 'Pro' }]) {
  const asked: [string, Record<string, unknown>][] = []
  const hears = (name: string, answer: (input: Record<string, unknown>) => unknown) => (input: Record<string, unknown>) => {
    asked.push([name, input])
    return answer(input)
  }
  const handlers: Record<keyof typeof TOMLS, Handlers> = {
    accounts: {
      show: () => [{ frame: '' }, { item: '7', title: 'Alice', 'entity.customer': 'Alice@Example.com' }, { item: 'none', title: 'Nobody' }],
      account: ({ customer }) => (customer === 'alice@example.com' ? [{ frame: '', name: 'Alice' }, { item: 'since', title: 'Since May' }] : []),
      delete: hears('delete', () => undefined),
    },
    orders: {
      show: hears('orders.show', ({ 'openspot.route': route }) => (route ? [{ frame: '', title: `Order ${route}` }, { button: 'refund', title: 'Refund', scope: 'spot' }] : [{ frame: '' }, { item: '1', title: '#1', 'entity.customer': 'alice@example.com' }, { item: '2', title: '#2' }])),
      mine: ({ customer }) => (customer === 'alice@example.com' ? [{ item: '1', title: '#1', action: 'route push 1' }, { button: 'refund', title: 'Refund', scope: 'item' }] : []),
      refund: hears('refund', ({ amount }) => (amount === undefined ? [{ form: 'refund', title: 'Refund' }, { field: 'amount', type: 'number' }, { button: 'refund', title: 'Refund' }] : undefined)),
    },
    stripe: { plans: stripe, 'cancel-all': hears('cancel-all', () => undefined) },
  }
  const served = Object.fromEntries(Object.entries(TOMLS).map(([name, toml]): [string, Served] => {
    const { title = name, actions } = new SpotToml(toml)
    return [name, { handlers: handlers[name as keyof typeof TOMLS], inputs: Object.fromEntries(Object.entries(actions).map(([action, { inputs }]) => [action, inputs])), settings: {}, bindings: {}, toml, title }]
  }))
  const config: Config = { members: {}, roles: { anyone: { members: [], can } }, settings: {}, entities: { customer: { title: 'Customers', key: EMAIL, isLoose: true, list: 'accounts' } } }
  const worker = server({ config, served })
  const call = async (spot: string, word: string, input: Record<string, string | string[]> = {}) => {
    const body = [`arg=${word}`, ...Object.entries(input).map(([key, each]) => `input.${key}=${each}`)].join('\n')
    return worker.fetch(new Request(`http://localhost/spots/${spot}`, { method: 'POST', body }), {} as Env)
  }
  return {
    asked, call,
    text: async (path: string) => (await worker.fetch(new Request(`http://localhost${path}`), {} as Env)).text(),
    frame: async (spot: string, word: string, input: Record<string, string> = {}) => new Frame(await (await call(spot, word, input)).text()),
  }
}

const ALL = ['accounts', 'orders', 'stripe']
const ALICE = { 'openspot.route': 'alice%40example.com' }
const NONE = { fields: [], children: [] }
const rowsOf = (frame: Frame) => frame.tree.rows.map(({ block, section }) => `${section ?? ''}: ${value(block, 'title')}`)
const offers = (frame: Frame, at: number) => frame.menu.ofItem(frame.tree.rows[at].block).map(id)

describe('the list of an entity', () => {
  it('stands on the board in place of the spot that lists it and of one that shows nothing itself', async () => {
    const listed = await shop(ALL).text('/spots')
    expect([...listed.matchAll(/^item=(.*)$/gm)].map(([, name]) => name)).toEqual(['customer', 'orders'])
  })

  it('opens the page of a row that names one, and offers there what every spot does with it', async () => {
    const frame = await shop(ALL).frame('customer', 'show')
    expect(value(frame.tree.rows[0].block, 'action')).toBe('route push "alice%40example.com" --title "Alice"')
    expect(offers(frame, 0)).toEqual(['stripe--cancel-all', 'accounts--delete'])
    expect(offers(frame, 1)).toEqual([])
  })

  it('offers the one whose key a person types in the search of the board', async () => {
    const { frame } = shop(ALL)
    expect(value((await frame('customer', 'search', { 'openspot.query': ' New@Person.io ' })).tree.rows[0].block, 'action')).toContain('new%40person.io')
    expect((await frame('customer', 'search', { 'openspot.query': 'new' })).tree.rows).toEqual([])
  })
})

describe('the page of an entity', () => {
  it('has a section for each spot that knows it, whose rows offer only what their own spot does', async () => {
    const frame = await shop(ALL).frame('customer', 'show', ALICE)
    expect(value(frame.tree.root!, 'title')).toBe('Alice')
    expect(rowsOf(frame)).toEqual(['Accounts: Since May', 'Orders: #1', 'Stripe: Pro'])
    expect([0, 1, 2].map((at) => offers(frame, at))).toEqual([[], ['orders--refund'], []])
    expect(frame.menu.ofSpot.map(id)).toEqual(['stripe--cancel-all', 'accounts--delete'])
    expect(frame.footButtons.map(id)).toEqual(['stripe--cancel-all', 'accounts--delete'])
  })

  it('shows and does only what the roles of the caller allow', async () => {
    const { frame, call, asked } = shop(['accounts.show', 'accounts.account', 'orders'])
    const page = await frame('customer', 'show', ALICE)
    expect(rowsOf(page)).toEqual(['Accounts: Since May', 'Orders: #1'])
    expect(page.menu.ofSpot).toEqual([])
    expect((await call('customer', 'stripe--cancel-all', ALICE)).status).toBe(403)
    expect((await call('customer', 'accounts--delete', ALICE)).status).toBe(403)
    expect(asked).toEqual([])
    expect((await shop(['orders.refund']).call('customer', 'show')).status).toBe(404)
  })

  it('says which spot failed, and shows the others', async () => {
    const frame = await shop(ALL, () => { throw Object.assign(new Error('Stripe is away.'), { status: 502 }) }).frame('customer', 'show', ALICE)
    expect(rowsOf(frame)).toEqual(['Accounts: Since May', 'Orders: #1', 'Stripe: Stripe didn’t answer'])
  })

  it('comes first without its slow parts when the caller asks for it in parts, and asks each spot once', async () => {
    let plans = 0
    const { frame, call } = shop(ALL, () => ++plans && new Promise((resolve) => setTimeout(() => resolve([{ item: 'pro', title: 'Pro' }]), 1500)))
    const [first, last] = (await (await call('customer', 'show', { ...ALICE, 'openspot.parts': 'true' })).text()).split('\n---\n').map((text) => new Frame(text))
    expect(rowsOf(first)).toEqual(['Accounts: Since May', 'Orders: #1', 'Stripe: Loading…'])
    expect(rowsOf(last)).toEqual(['Accounts: Since May', 'Orders: #1', 'Stripe: Pro'])
    expect(plans).toBe(1)
    expect(rowsOf(await frame('customer', 'show', ALICE)).at(-1)).toBe('Stripe: Pro')
  })

  it.each(['al~ice@example.com', 'a/b@example.com'])('opens for the key %s, from its list and from a row of another spot', async (key) => {
    const { frame } = shop(ALL)
    const found = value((await frame('customer', 'search', { 'openspot.query': key })).tree.rows[0].block, 'action')
    const route = /^route push "([^"]*)"/.exec(found ?? '')?.[1] ?? ''
    expect(value((await frame('customer', 'show', { 'openspot.route': route })).tree.root ?? NONE, 'title')).toBe(key)
    expect(value((await frame('orders', 'show', { 'openspot.route': `~customer/${encodeURIComponent(key)}` })).tree.root ?? NONE, 'title')).toBe(key)
  })

  it('says so when no spot knows the key', async () => {
    expect(rowsOf(await shop(ALL, () => []).frame('customer', 'show', { 'openspot.route': 'new%40person.io' }))).toEqual([': No spot knows this customer'])
  })

  it('runs an action of a row in its own spot, by the names that the spot knows, and asks its form first', async () => {
    const { frame, call, asked } = shop(ALL)
    const input = { ...ALICE, 'openspot.item': 'orders--1' }
    expect(id((await frame('customer', 'orders--refund', input)).tree.root!)).toBe('orders--refund')
    await call('customer', 'orders--refund', { ...input, amount: '20' })
    expect(asked.at(-1)).toEqual(['refund', { 'openspot.item': '1', customer: 'alice@example.com', amount: 20 }])
  })

  it('opens a sheet of a spot in its place, whose actions still run there', async () => {
    const { frame, call, asked } = shop(ALL)
    const page = await frame('customer', 'show', ALICE)
    expect(value(page.tree.rows[1].block, 'action')).toBe('route push "alice%40example.com/orders/1"')
    const route = { 'openspot.route': 'alice%40example.com/orders/1' }
    const order = await frame('customer', 'show', route)
    expect(value(order.tree.root!, 'title')).toBe('Order 1')
    expect(order.menu.ofSpot.map(id)).toEqual(['orders--refund'])
    await call('customer', 'orders--refund', { ...route, amount: '5' })
    expect(asked.at(-1)?.[1]).toMatchObject({ 'openspot.route': '1', amount: 5 })
  })
})

describe('a page that is asked for again', () => {
  it('keeps the slow part that it shows until that comes, with no word that it loads', () => {
    const shown = new Frame('frame=\n\nbox=parts\nrole=list\n\nitem=a\nparent=parts\ntitle=Paid\nhides=cancel\n\nitem=b\nparent=parts\ntitle=Pro\n')
    const next = shown.refreshed('frame=\n\nbox=parts\nrole=list\n\nitem=a\nparent=parts\ntitle=Refunded\n\nitem=said\nparent=parts\ntitle=Loading…\nloading=true\n\nbutton=cancel\ntitle=Cancel\nscope=item\n')
    expect(rowsOf(next)).toEqual([': Refunded', ': Pro'])
    expect(offers(next, 0)).toEqual([])
  })
})

describe('a row about an entity in any other spot', () => {
  it('opens its page there, and offers what every spot does with it, with the words that it waits by', async () => {
    const { frame, call, asked } = shop(ALL)
    const orders = await frame('orders', 'show')
    expect(offers(orders, 0)).toEqual(['customer--open', 'customer--stripe--cancel-all', 'customer--accounts--delete'])
    expect(offers(orders, 1)).toEqual([])
    expect(value(orders.menu.ofItem(orders.tree.rows[0].block)[1], 'confirm')).toBe('Cancelling all.')
    await call('orders', 'customer--stripe--cancel-all', { 'openspot.item': '1', 'openspot.item.data.entity.customer': 'alice@example.com' })
    expect(asked.at(-1)).toEqual(['cancel-all', expect.objectContaining({ customer: 'alice@example.com' })])
    const page = await frame('orders', 'show', { 'openspot.route': '~customer/alice%40example.com' })
    expect(rowsOf(page)).toEqual(['Accounts: Since May', 'Orders: #1', 'Stripe: Pro'])
    expect(value(page.tree.rows[1].block, 'action')).toBe('route push "~customer/alice%40example.com/orders/1"')
    await call('customer', 'orders--refund', { 'openspot.route': 'alice%40example.com', 'openspot.items': ['orders--1'], amount: '3' })
    expect(asked.at(-1)).toEqual(['refund', { 'openspot.items': ['1'], customer: 'alice@example.com', amount: 3 }])
    await call('orders', 'customer--orders--refund', { 'openspot.route': '~customer/alice%40example.com', 'openspot.item': 'orders--1', amount: '3' })
    expect(asked.at(-1)).toEqual(['refund', { 'openspot.item': '1', customer: 'alice@example.com', amount: 3 }])
  })
})

describe('the spot.toml of an entity', () => {
  it('has each input on a line of its own, as the app reads it', async () => {
    expect(await shop(ALL).text('/spots/customer/spot.toml')).toContain('[actions."orders--refund"]\nclose = false\ninputs."amount" = { type = "number" }\n')
  })
})

describe('[entities] of server.toml', () => {
  const spots = { accounts: { settings: {} } as SpotFolder }
  it('takes an email or a pattern as the key', () => {
    expect(configOf({ entities: { customer: { key: 'email', list: 'accounts' }, order: { title: 'Order', key: { pattern: '#\\d+' } } } }, spots).entities).toEqual({
      customer: { title: 'customer', key: EMAIL, isLoose: true, list: 'accounts' }, order: { title: 'Order', key: '#\\d+' },
    })
  })
  it.each([
    [{ accounts: { key: 'email' } }, 'has the name of a spot'],
    [{ customer: { key: 'email', list: 'none' } }, 'names no spot'],
    [{ customer: {} }, 'is not "email" or'],
    [{ customer: { key: { pattern: '(' } } }, 'no regular expression'],
    [{ 'a--b': { key: 'email' } }, 'lowercase letters'],
  ])('refuses %j', (entities, why) => expect(() => configOf({ entities }, spots)).toThrow(why))
})
