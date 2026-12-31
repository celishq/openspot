import type { Block } from '../src/sheets/block.ts'
import { sheetOf, waitingRow } from '../src/sheets/job-sheet.ts'
import { TimeZone } from '../src/time-zone.ts'
import type { Approval } from '../src/jobs/approval.ts'
import type { JobRecord } from '../src/jobs/job-records.ts'

/** What a made-up spot is called with: its word, the route of its sheet, and what a person typed or picked. */
export interface Call {
  word: string
  route: string
  inputs: Record<string, string>
}

/** A made-up spot: what its `spot.toml` says, and what it answers. */
export interface Sample {
  title: string
  icon: string
  detail?: string
  toml?: string
  /** The sizes of its card, and the blocks that it draws there when it draws its own. */
  sizes?: string
  card?: Block[]
  answer: (call: Call) => Block[] | string
}

const ORDERS: [string, string, number, string][] = [
  ['10482', 'Maria Silva', 84.5, 'Paid'], ['10481', 'Jonas Weber', 42, 'Shipped'], ['10480', 'Aiko Tanaka', 219.9, 'Paid'], ['10479', 'Priya Nair', 18, 'Refunded'],
  ['10478', 'Tom Becker', 64.25, 'Shipped'], ['10477', 'Lucía Fernández', 129, 'Paid'], ['10476', 'Noah Martin', 35.4, 'Late'], ['10475', 'Emma Rossi', 77, 'Shipped'],
  ['10474', 'Oleh Kovalenko', 250, 'Paid'], ['10473', 'Sara Lindqvist-Johansson', 12.99, 'Shipped'], ['10472', 'David Cohen', 99, 'Paid'], ['10471', 'Chloé Dubois', 58.75, 'Shipped'],
]
const emailOf = (name: string) => `${name.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase().replace(/[^a-z]+/g, '.')}@example.com`
const priced = (amount: number) => `$${amount.toFixed(2)}`
const row = (item: string, title: string, detail: string, more: Block = {}): Block => ({ item, title, detail, ...more })
const fact = (item: string, title: string, detail: string) => row(item, title, detail, { selectable: false })

const HOUR = 3_600_000
const ASKED = Date.UTC(2026, 11, 29, 9, 40)
const request: JobRecord = { id: 'r1', spot: 'refunds', action: 'large-refund', title: 'Refund of $80', asker: 'maria', state: 'waiting', approval: 'approve', shown: JSON.stringify({ order: '10482', customer: 'Maria Silva', amount: '$80.00', why: 'Arrived broken' }), round: 1, due: ASKED + 24 * HOUR, started: ASKED } as unknown as JobRecord

/** The requests that the refunds of the demo hold; an answer changes them until the page loads again. */
const jobs = [request]

/** The refunds given back, with the order of each. */
const REFUNDS: [string, string, string, string][] = [['a', '10479', '$18.00', 'Never arrived'], ['b', '10472', '$24.50', 'Arrived broken']]
const customerOf = (order: string) => ORDERS.find(([id]) => id === order)?.[1] ?? ''

/** Whether the order `id` is what a person looks for, by its number, or the name or the email of its customer. */
const isSought = (query: string, id: string) => [id, customerOf(id), emailOf(customerOf(id))].some((text) => text.toLowerCase().includes(query.toLowerCase().replace(/^#/, '')))

const refundForm: Block[] = [
  { form: 'refund', title: 'Refund an order' },
  { field: 'order', title: 'Order', placeholder: '10482', required: true },
  { field: 'amount', title: 'Amount in dollars', type: 'number', required: true },
  { field: 'reason', title: 'Why', type: 'choice', option: ['Arrived broken', 'Never arrived', 'Changed their mind'] },
  { field: 'note', title: 'Note for the customer', type: 'multiline' },
  { button: 'refund', title: 'Refund' },
]

function refunds({ word, route, inputs }: Call): Block[] | string {
  if (word === 'refund') {
    if (inputs.order === undefined) return refundForm
    if (Number(inputs.amount) > 100) return 'error=You can refund up to $100. Ask a lead about more.\n'
    return ''
  }
  if (word === 'approve') {
    jobs[0] = { ...request, state: 'done', judge: 'you' }
    return sheetOf(jobs[0], { isTheirs: false } as Approval, new TimeZone())
  }
  if (word === 'search') {
    const waits = jobs.filter(({ state }) => state === 'waiting' && isSought(inputs['openspot.query'], '10482'))
    const given = REFUNDS.filter(([, order]) => isSought(inputs['openspot.query'], order))
    return [
      ...waits.map(() => row('waits', 'Refund of $80 · #10482', 'Waiting for approval', { icon: 'hourglass', action: 'route push job/r1' })),
      ...given.map(([id, order, amount, why]) => row(id, `Refund of ${amount} · #${order}`, why, { icon: 'checkmark.circle', action: `route push refund/${id}` })),
    ]
  }
  const [id, order, amount, why] = REFUNDS.find(([each]) => route === `refund/${each}`) ?? []
  if (id) return [{ frame: '', title: `Refund of ${amount}`, detail: 'Paid back' }, fact('order', 'Order', `#${order}`), fact('who', 'Customer', customerOf(String(order))), fact('why', 'Why', String(why))]
  if (route.startsWith('job/')) return sheetOf(jobs[0], { isTheirs: true } as Approval, new TimeZone())
  return [
    ...waitingRow(jobs.filter((job) => job.state === 'waiting')),
    row('new', 'Refund an order', 'Up to $100', { icon: 'creditcard', action: 'refund' }),
    ...REFUNDS.map(([item, order, amount, why]) => row(item, customerOf(order), `${amount} · ${why} · today`, { icon: 'checkmark.circle', action: `route push refund/${item}` })),
  ]
}

function orders({ word, route, inputs }: Call): Block[] {
  if (word === 'cancel') return []
  if (word === 'search') {
    return [
      ...ORDERS.filter(([order]) => isSought(inputs['openspot.query'], order)).map(([order, who, sum, now]) => row(order, `#${order} · ${who}`, `${priced(sum)} · ${now} · today`, { icon: now === 'Late' ? 'exclamationmark.triangle' : 'shippingbox', action: `route push order/${order} --title "#${order}"` })),
      { button: 'cancel', title: 'Cancel the order', icon: 'xmark', scope: 'item', confirm: 'Cancelling the order.' },
    ]
  }
  const [id, name, amount, state] = ORDERS.find(([each]) => route === `order/${each}`) ?? []
  if (!id) return ORDERS.map(([order, who, sum, now]) => row(order, who, `#${order} · ${priced(sum)} · ${now}`, { icon: now === 'Late' ? 'exclamationmark.triangle' : 'shippingbox', action: `route push order/${order} --title "#${order}"` }))
  return [
    { frame: '', title: `#${id}`, detail: state },
    fact('who', 'Customer', String(name)), fact('mail', 'Email', emailOf(String(name))), fact('sum', 'Total', priced(Number(amount))), fact('at', 'Ordered', 'Today, 09:12'), fact('to', 'Ships to', 'Porto, Portugal'),
    row('track', 'Track the parcel', 'DHL', { icon: 'shippingbox', action: 'link open https://example.com' }),
  ]
}

const list = (...blocks: Block[]) => () => blocks

/** The spots of a made-up team, by id. */
export const TEAM: Record<string, Sample> = {
  refunds: { title: 'Refunds', icon: 'creditcard', sizes: 'strip,wide,small', detail: '1 waits for you', toml: '[actions.refund]\ntitle = "Refund"\n[actions.approve]\ntitle = "Approve a refund"\n[on]\nsearch = true\n', answer: refunds },
  orders: { title: 'Orders', icon: 'shippingbox', detail: '12 today', toml: '[on]\nsearch = true\n[actions.cancel]\ndestructive = true\n', sizes: 'large,strip,square,wide,small', card: [{ frame: '', class: 'gap-inner' }, { number: 'orders', variant: 'series', title: 'Orders today', class: 'card:flex grow small:hidden wide:hidden strip:hidden', value: [3, 5, 4, 8, 6, 9, 12, 7, 10, 14, 11, 12] }], answer: orders },
  deploys: {
    title: 'Deploys', icon: 'arrow.up.circle', detail: 'All live', toml: '[actions.rollback]\ntitle = "Roll back"\nconfirm = "Rolling back the website to build 411."\ndestructive = true\n',
    answer: ({ word }) => (word === 'rollback' ? '' : [
      row('web', 'Website', 'Build 412 · 14 minutes ago', { icon: 'globe' }), row('api', 'API', 'Build 988 · yesterday', { icon: 'server.rack' }), row('ios', 'iPhone app', 'In review since Monday', { icon: 'iphone' }),
      { button: 'rollback', title: 'Roll back the website', icon: 'arrow.uturn.backward', confirm: 'Rolling back the website to build 411.' },
    ]),
  },
  'on-call': { title: 'On call', icon: 'phone', detail: 'Jonas until Friday', answer: list(row('now', 'Jonas Weber', 'Until Friday, 09:00', { icon: 'phone' }), row('next', 'Aiko Tanaka', 'From Friday', { icon: 'clock' }), row('then', 'You', 'From 8 January', { icon: 'clock' })) },
  access: { title: 'Access', icon: 'key', sizes: 'small,wide', answer: list(row('db', 'Read the database', 'For one hour', { icon: 'cylinder' }), row('admin', 'Admin panel', 'For today', { icon: 'lock' })) },
  flags: { title: 'Feature flags', icon: 'flag', sizes: 'small,wide', detail: '3 on', answer: list(row('a', 'New checkout', 'On for 20%', { icon: 'flag' }), row('b', 'Dark invoices', 'On for everyone', { icon: 'flag' }), row('c', 'Gift cards', 'Off', { icon: 'flag' })) },
  invoices: { title: 'Invoices', icon: 'doc.text', sizes: 'small,wide', answer: () => 'frame=\n' },
  runbooks: { title: 'Runbooks', icon: 'book', sizes: 'small,wide', answer: list(row('a', 'The website is down', 'Read it first', { icon: 'book' }), row('b', 'Payments fail', 'Updated in November', { icon: 'book' })) },
  status: { title: 'Status', icon: 'waveform.path.ecg', detail: '98% up', sizes: 'square,small', card: [{ frame: '' }, { number: 'up', variant: 'ring', title: 'Status', value: 98, max: 100, unit: '%', class: 'card:flex grow h-full' }], answer: () => new Error('The status page didn\'t answer in 10 seconds.') as never },
}
