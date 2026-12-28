import { describe, expect, it } from 'vitest'
import { form, sheet } from '../../src/web/draw/sheet.ts'
import { menuOf } from '../../src/web/draw/menu.ts'
import { id } from '../../src/web/draw/blocks.ts'

const LIST = 'frame=\n\nitem=a\ntitle=Alpha\nkeywords=first\n\nitem=b\ntitle=Beta\ndetail=Second one\nhides=trash\n\nitem=note\ntitle=A note\nselectable=false\n\nbutton=trash\ntitle=Trash\n\nbutton=refresh\ntitle=Refresh\nscope=spot\n'

describe('a sheet of a page', () => {
  it('draws each item as a button, with a menu where a button acts on it', () => {
    const drawn = sheet(LIST)
    expect([...drawn.matchAll(/data-press="([^"]+)"/g)].map(([, press]) => press)).toEqual(['a', 'b'])
    expect([...drawn.matchAll(/data-more="([^"]+)"/g)].map(([, more]) => more)).toEqual(['a'])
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
    expect(menuOf(LIST).ofSpot.map(id)).toEqual(['refresh'])
    expect(menuOf('frame=\nclass=gap-inner\n\nbutton=go\ntitle=Go\n').ofSpot).toEqual([])
    expect(menuOf('frame=\n\ntext=a\nvalue=A\n\nbutton=go\ntitle=Go\n').ofSpot.map(id)).toEqual(['go'])
  })
})
