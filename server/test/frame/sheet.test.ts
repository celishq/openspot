import { describe, expect, it } from 'vitest'
import { Frame } from '../../src/frame/frame.ts'
import * as html from '../../src/frame/html/sheet.ts'
import { id } from '../../src/frame/blocks.ts'

const sheet = (text: string, query?: string) => html.sheet(new Frame(text), { query })
const form = (text: string, typed?: Record<string, string[]>, error?: string) => html.form(new Frame(text), typed, error)

const LIST = 'frame=\n\nitem=a\ntitle=Alpha\nkeywords=first\n\nitem=b\ntitle=Beta\ndetail=Second one\nhides=trash\n\nitem=note\ntitle=A note\nselectable=false\n\nbutton=trash\ntitle=Trash\n\nbutton=refresh\ntitle=Refresh\nscope=spot\n'

describe('a sheet of a page', () => {
  it('draws each item as a button', () => {
    const drawn = sheet(LIST)
    expect([...drawn.matchAll(/data-press="([^"]+)"/g)].map(([, press]) => press)).toEqual(['a', 'b'])
    expect(drawn).toContain('A note')
  })

  it('lists only the items that the query finds, by title, detail and keyword', () => {
    expect(sheet(LIST, 'first')).toContain('Alpha')
    expect(sheet(LIST, 'first')).not.toContain('Beta')
    expect(sheet(LIST, 'sec one')).toContain('Beta')
    expect(sheet(LIST, 'zzz')).toContain('No results')
    expect(sheet('frame=\n')).toContain('Nothing here yet')
  })

  it('escapes every word of a frame', () => {
    const bad = '"><img src=x onerror=alert(1)>'
    const text = `frame=\nclass=gap-inner\n\nbutton=${bad}\ntitle=${bad}\nicon=${bad}\n\nfield=${bad}2\ntitle=${bad}\nvalue=${bad}\nplaceholder=${bad}\n\nfield=c\ntype=choice\ntitle=${bad}\n\noption=${bad}3\nparent=c\ntitle=${bad}\ncolor=${bad}\n\ntext=${bad}4\nvalue=${bad}\ncolor=${bad}\n\npicture=${bad}5\nvalue=https://x.example/${bad}\n\nbox=list\nrole=list\n\nitem=${bad}6\nparent=list\ntitle=${bad}\ndetail=${bad}\n`
    expect(sheet(text)).toContain('&lt;img')
    expect(sheet(text)).not.toContain('<img src=x')
    expect(form(text.replace('frame=', `form=${bad}`), {}, bad)).not.toContain('<img')
  })

  it('draws a control for each type of field', () => {
    const drawn = sheet('frame=\nclass=gap-inner\n\nfield=on\ntype=bool\nvalue=true\n\nfield=size\ntype=choice\nvalue=m\n\noption=s\nparent=size\n\noption=m\nparent=size\n\nfield=level\ntype=number\nvariant=slider\nvalue=40\n\nfield=note\nvariant=multiline\nvalue=Hi\n\nfield=at\ntype=file\n')
    expect(drawn).toMatch(/type="checkbox" role="switch"[^>]* checked/)
    expect(drawn).toMatch(/<select[^>]*data-field="size"[^>]*><option value="s">s<\/option><option value="m" selected>/)
    expect(drawn).toMatch(/type="range"[^>]*data-field="level"[^>]*value="40"/)
    expect(drawn).toMatch(/<textarea[^>]*data-field="note"[^>]*>Hi<\/textarea>/)
    expect(drawn).toContain('Needs the Mac app')
  })
})

describe('a form of a page', () => {
  const FORM = 'form=refund\ntitle=Refund\n\nfield=order\ntitle=Order\nrequired=true\n\nfield=amount\ntype=number\ntitle=Amount\nvalue=5\n\nbutton=refund\ntitle=Refund it\n'

  it('names Save by the button of its action, and keeps what was typed beside why it was refused', () => {
    const drawn = form(FORM, { order: ['ch_1'] }, 'amount must be a number.')
    expect(drawn).toContain('data-form="refund"')
    expect(drawn).toContain('Refund it')
    expect(drawn).toMatch(/data-field="order"[^>]*required[^>]*value="ch_1"/)
    expect(drawn).toMatch(/data-field="amount"[^>]*inputmode="decimal"[^>]*value="5"/)
    expect(drawn).toContain('<p class="w-error" role="alert">amount must be a number.</p>')
  })
})

describe('the menus of a frame', () => {
  it('part the buttons of an item from those of the spot, and leave out one that a layout shows', () => {
    expect(new Frame(LIST).menu.ofSpot.map(id)).toEqual(['refresh'])
    expect(new Frame('frame=\nclass=gap-inner\n\nbutton=go\ntitle=Go\n').menu.ofSpot).toEqual([])
    expect(new Frame('frame=\n\ntext=a\nvalue=A\n\nbutton=go\ntitle=Go\n').menu.ofSpot.map(id)).toEqual(['go'])
  })
})

describe('a frame that a page shows', () => {
  it('knows whether it is a form, can be searched and what it offers', () => {
    const form = new Frame('form=refund\n\nfield=order\n')
    const list = new Frame('frame=\n\nfield=find\nvariant=search\n\nitem=a\naction=open\n\nbutton=go\n')
    expect([form.isForm, form.searches, list.isForm, list.searches]).toEqual([true, false, false, true])
    expect(['open', 'go', 'a'].map((name) => list.offers(name))).toEqual([true, true, false])
    expect([list.find('a'), list.find('go'), list.find('none')].map((block) => block && id(block))).toEqual(['a', 'go', undefined])
  })

  it('is read again only when a part of it counts down', () => {
    const still = new Frame('frame=\n\ntext=t\nvalue=Hi\n')
    expect(still.at(1)).toBe(still)
    expect(sheet('frame=\nclass=gap-inner\n\ntext=t\nuntil=1970-01-01T00:03:42Z\n')).not.toContain('3:42')
    expect(html.sheet(new Frame('frame=\nclass=gap-inner\n\ntext=t\nuntil=1970-01-01T00:03:42Z\n').at(0))).toContain('3:42')
  })

  it('keeps its fields, its rows and its menus when it holds a view that only the Mac app draws', () => {
    const drawn = form('form=refund\n\nchart=c\n\nfield=amount\nparent=c\ntitle=Amount\n\nchart=refund\ntitle=Chart\n\nbutton=refund\ntitle=Send\n')
    expect(drawn).toContain('data-field="amount"')
    expect(drawn).toContain('>Send<')
    const list = new Frame('frame=\n\nchart=sales\nclass=sheet:h-20\n\nitem=a\n\nitem=b\n\nbutton=trash\n')
    expect([list.tree.rows.length, list.menu.ofSpot.length]).toEqual([2, 0])
  })
})

it('gives a field that takes files a row for each, with how far it is or why it failed', () => {
  const text = 'form=attach\n\nfield=receipt\ntype=file\ntitle=Receipt\n\nfield=photos\ntype=[file]\ntitle=Photos\n'
  const added = [{ id: 1, name: '<a>.pdf', size: 1_250_000, state: { is: 'coming' as const, sent: 0.5 } }, { id: 2, name: 'b.pdf', size: 900, state: { is: 'sent' as const, text: 'upload:x/b.pdf' } }, { id: 3, name: 'c.pdf', size: 5, state: { is: 'failed' as const, why: 'It was not sent.' } }]
  expect(form(text)).toMatch(/data-file="receipt"[^>]*><[\s\S]*Choose files…[\s\S]*data-file="photos"[^>]* multiple/)
  const drawn = html.form(new Frame(text), {}, undefined, { photos: added })
  for (const words of ['&lt;a&gt;.pdf', '50% of 1.3 MB', '900 bytes', 'It was not sent.', 'data-resend="3"', 'Add more files…']) expect(drawn).toContain(words)
})
