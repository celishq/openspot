import { describe, expect, it } from 'vitest'
import { card } from '../../src/frame/html/card.ts'
import { readFrame } from '../../src/frame/tree.ts'

describe('a tick', () => {
  const frame = 'frame=\nclass=gap-part\n\nbox=row\nclass=flex-row\ncolor=#FF9500\n\nfield=t\nparent=row\ntype=bool\nvariant=tick\ntitle=Send\nvalue=false\n'

  it('draws on a card as a ring in the colour it takes from its parents, beside its words', () => {
    const drawn = card(readFrame(frame), 'strip')
    expect(drawn).toMatch(/<span class="f-tick-mark"><i class="f-tick-ring" style="color:#FF9500"><\/i><\/span>/)
    expect(drawn).not.toMatch(/class="f-part f-switch/)
  })

  it('draws ticked as a check, with its words faded', () => {
    const drawn = card(readFrame(frame.replace('value=false', 'value=true')), 'strip')
    expect(drawn).toContain('f-tick-check')
    expect(drawn).toContain('f-tick-line f-on')
  })

})

describe('a ring', () => {
  const frame = 'frame=\nclass=gap-part\n\nnumber=r\nclass=grow\ntype=ring\ntitle=CPU\ndetail=busy\nvalue=23\nmax=100\nunit=%\n'

  it('draws its arcs by share of the circle, the first part from the top', () => {
    const drawn = card(readFrame(frame), 'square')
    expect(drawn).toMatch(/<circle class="f-arc" pathLength="100" stroke="[^"]+" stroke-dasharray="23 100" stroke-dashoffset="-0"/)
  })

  it('keeps its value on one line, with its title above it for a big ring and below it for a small one', () => {
    const drawn = card(readFrame(frame), 'square')
    expect(drawn).toContain('<span class="f-ring-value"><span class="f-figure">23<span class="f-unit">%</span></span>')
    expect(drawn).toMatch(/f-ring-head">CPU.*f-ring-face.*f-ring-foot">CPU/)
  })
})

describe('a grid', () => {
  it('lets its rows shrink below their content to share the height it has', () => {
    const drawn = card(readFrame('frame=\n\nbox=g\nclass=grid grid-cols-2 grow\n\ntext=a\nparent=g\ntitle=A\n'), 'square')
    expect(drawn).toContain('grid-auto-rows:minmax(0,auto)')
  })
})

describe('a bar', () => {
  const bar = (fields: string) => card(readFrame(`frame=\nclass=gap-part\n\nnumber=b\nclass=grow\ntype=bar\nmax=10\n${fields}`), 'strip')

  it('draws no head when it has no title and shows no number', () => {
    expect(bar('value=4\ndisplay=\n')).not.toContain('f-bar-head')
    expect(bar('value=4\ntitle=CPU\n')).toContain('f-bar-head')
  })

  it('leaves a gap before each part but the last', () => {
    expect(bar('\npart=a\nvalue=4\n\npart=b\nvalue=6\n')).toMatch(/width:calc\(40% - var\(--f-bar-gap\)\).*width:calc\(60%\)/)
  })

  it('marks a detail under a head, which a shorter room drops first', () => {
    expect(bar('value=4\ntitle=CPU\ndetail=busy\n')).toContain('f-bar-detail f-after-head')
    expect(bar('value=4\ndisplay=\ndetail=busy\n')).toMatch(/f-bar-detail"/)
  })
})

describe('a list', () => {
  const list = 'frame=\nclass=gap-part\n\nitems=list\nclass=grow\n\n'
  const rows = `${list}item=a\nparent=list\ntitle=A\n\nitem=b\nparent=list\ntitle=B\npin=bottom\n\nitem=c\nparent=list\ntitle=C\npin=top\n\nitem=d\nparent=list\ntitle=D\n`

  it('draws its rows pinned to the top first and those pinned to the bottom last, set apart by a rule', () => {
    const drawn = card(readFrame(rows), 'large')
    expect([...drawn.matchAll(/f-title f-truncate">(\w)</g)].map((found) => found[1])).toEqual(['C', 'A', 'D', 'B'])
    expect(drawn).toMatch(/D<\/span>.*f-pin-rule.*B<\/span>/)
  })

  it('draws no rule when nothing scrolls between its pinned rows', () => {
    expect(card(readFrame(`${list}item=b\nparent=list\ntitle=B\npin=bottom\n`), 'large')).not.toContain('f-pin-rule')
  })
})

describe('a part filled with a tone', () => {
  const frame = 'frame=\nclass=gap-part\n\ntext=t\nclass=bg-bad rounded-full\ntitle=until 09:45\n'

  it('writes its words in white on the red, unless it names an ink', () => {
    expect(card(readFrame(frame), 'strip')).toContain('background:var(--f-bad);color:var(--f-on-tone)')
    expect(card(readFrame(frame.replace('bg-bad', 'bg-bad text-ink')), 'strip')).not.toContain('--f-on-tone')
  })
})

describe('a part bordered in its colour', () => {
  const frame = 'frame=\nclass=gap-part\n\ntext=t\nclass=size-3 rounded-full border border-current\ncolor=#FF9500\n'

  it('draws its border in its colour, else in its words’ colour', () => {
    expect(card(readFrame(frame), 'strip')).toContain('box-shadow:inset 0 0 0 1px #FF9500')
    expect(card(readFrame(frame.replace('color=#FF9500\n', '')), 'strip')).toContain('box-shadow:inset 0 0 0 1px currentColor')
  })
})

describe('a text', () => {
  it('writes the words of its value', () => {
    expect(card(readFrame('frame=\nclass=gap-part\n\ntext=t\nvalue=Holiday\n'), 'strip')).toContain('<span class="f-title">Holiday</span>')
  })
})

describe('a frame of the app protocol', () => {
  const draw = (text: string, size: 'small' | 'wide' | 'square' | 'strip' | 'large' = 'square') => card(readFrame(text), size)

  it('draws a number by its variant, with the numbers whose parent it is as its parts', () => {
    const drawn = draw('frame=\nclass=gap-part\n\nnumber=b\nclass=grow\nvariant=bar\nmax=10\n\nnumber=b-a\nparent=b\ntitle=A\nvalue=4\ncolor=accent\n\nnumber=b-c\nparent=b\ntitle=C\nvalue=6\n')
    expect(drawn).toContain('f-barred')
    expect(drawn).toMatch(/width:calc\(40% - var\(--f-bar-gap\)\).*width:calc\(60%\)/)
  })

  it('lists the parts of a number of variant list by their titles', () => {
    const drawn = draw('frame=\nclass=gap-part\n\nnumber=l\nvariant=list\nmax=10\n\nnumber=l-a\nparent=l\ntitle=Xcode builds\nvalue=4\n')
    expect(drawn).toContain('<span class="f-list-title">Xcode builds</span>')
  })

  it('draws a ring of variant ring', () => {
    expect(draw('frame=\nclass=gap-part\n\nnumber=r\nclass=grow\nvariant=ring\nvalue=23\nmax=100\n')).toContain('f-ringed')
  })

  it('draws a series of variant series as bars', () => {
    expect(draw('frame=\nclass=gap-part\n\nnumber=s\nclass=grow\nvariant=series\nvalue=1\nvalue=3\nvalue=2\n')).toContain('f-trend')
  })

  it('draws a field of type bool as a switch, and of variant tick as a tick', () => {
    expect(draw('frame=\nclass=gap-part\n\nfield=on\ntype=bool\ntitle=Awake\nvalue=true\n', 'strip')).toContain('f-switch f-on f-mini')
    expect(draw('frame=\nclass=gap-part\n\nfield=on\ntype=bool\nvariant=tick\ntitle=Send\nvalue=true\n', 'strip')).toContain('f-tick-check')
  })

  it('draws a field of type choice as its chosen option, read from the options whose parent it is', () => {
    const drawn = draw('frame=\nclass=gap-part\n\nfield=q\ntype=choice\nvalue=low\n\noption=high\nparent=q\ntitle=High\n\noption=low\nparent=q\ntitle=Low\n', 'strip')
    expect(drawn).toContain('<span class="f-menu">Low')
  })

  it('draws a field of variant slider as a slider, and of type shortcut as a key', () => {
    expect(draw('frame=\nclass=gap-part\n\nfield=v\ntype=number\nvariant=slider\nvalue=40\n', 'strip')).toContain('f-slider')
    expect(draw('frame=\nclass=gap-part\n\nfield=k\ntype=shortcut\nvalue=⌘K\n', 'strip')).toContain('f-key')
  })

  it('fills the size a picture of an icon names', () => {
    expect(draw('frame=\nclass=gap-part\n\npicture=p\nclass=size-5\nvalue=bell\n', 'strip')).toContain('f-picture f-fits')
    expect(draw('frame=\nclass=gap-part\n\npicture=p\nvalue=bell\n', 'strip')).not.toContain('f-fits')
  })

  it('draws a picture of its value', () => {
    expect(draw('frame=\nclass=gap-part\n\npicture=p\nclass=h-4\nvalue=bell\n', 'strip')).toMatch(/f-picture"><span class="f-icon"><svg/)
  })
})

describe('a square part in a row', () => {
  it('takes the height of its row, so its width follows from it', () => {
    const drawn = card(readFrame('frame=\n\nbox=row\nclass=flex-row grow\n\nnumber=r\nparent=row\nvariant=ring\nclass=aspect-square\nvalue=2\nmax=10\n'), 'wide')
    expect(drawn).toMatch(/f-kind-number" style="[^"]*height:100%;aspect-ratio:1/)
  })
})

describe('a card', () => {
  const tree = readFrame('frame=\n')

  it('is a capsule, round at its ends, when its corner is half its height, as the panel draws it', () => {
    const html = card(tree, 'wide')
    expect(html).toMatch(/border-radius:32px"/)
    expect(html).not.toMatch(/corner-shape/)
  })

  it('keeps a squircle corner when its corner is less than half its side', () => {
    expect(card(tree, 'large')).toMatch(/corner-shape:squircle/)
  })
})

describe('a stack', () => {
  const page = (id: string, word: string) => `box=${id}\nparent=due\nclass=grow\n\ntext=${id}.word\nparent=${id}\nvalue=${word}\n\n`

  it('draws its first page alone, as a card shows one page at a time', () => {
    const drawn = card(readFrame(`frame=\nclass=gap-inner\n\nbox=due\nrole=stack\nclass=grow sheet:hidden\n\n${page('a', 'uno')}${page('b', 'dos')}`), 'large')
    expect(drawn).toContain('uno')
    expect(drawn).not.toContain('dos')
  })
})

describe('a button that fills its room', () => {
  const row = (classes: string) => `frame=\nclass=gap-inner\n\nbox=row\nclass=flex-row gap-inner\n\nbutton=go\nparent=row\nclass=${classes}\ntitle=Show\n`

  it('is a bar of words when it grows or has a strong fill, and a chip else', () => {
    expect(card(readFrame(row('grow')), 'large')).toMatch(/class="f-filled"[^>]*>Show</)
    expect(card(readFrame(row('bg-accent')), 'large')).toMatch(/class="f-filled f-strong"[^>]*>Show</)
    expect(card(readFrame(row('self-center')), 'large')).toContain('f-chip-button')
  })

  it('takes the colour of its tone on the bar alone', () => {
    const drawn = card(readFrame(row('grow bg-bad')), 'large')
    expect(drawn).toMatch(/class="f-filled" style="background:var\(--f-bad\);color:var\(--f-on-tone\)"/)
    expect(drawn.match(/background:var\(--f-bad\)/g)).toHaveLength(1)
  })

  it('reaches past the side padding of its card when its row holds only such buttons', () => {
    expect(card(readFrame(row('grow')), 'large')).toContain('margin-inline:-9px')
    expect(card(readFrame(row('self-center')), 'large')).not.toContain('margin-inline')
    expect(card(readFrame(row('grow')), 'small')).not.toContain('margin-inline')
  })
})

describe('a text that fits its room', () => {
  it('draws the display face as tall as its height allows, and no wider than its room', () => {
    const drawn = card(readFrame('frame=\nclass=gap-inner\n\ntext=left\nclass=font-display wide:h-8\nvalue=21:05\n'), 'wide')
    expect(drawn).toMatch(/f-font-display[^>]*container-type:size/)
    expect(drawn).toMatch(/f-title" style="font-size:min\(80px,83\.82cqb,[\d.]+cqi\)">21:05/)
  })

  it('shrinks text-fit to its lines, down to 0.6 of its face', () => {
    const drawn = card(readFrame('frame=\nclass=gap-inner\n\ntext=word\nclass=font-heading text-fit line-clamp-2\nvalue=la cuchara\n'), 'large')
    expect(drawn).toMatch(/f-title" style="font-size:clamp\(14\.4px,[\d.]+cqi,24px\)">la cuchara/)
  })
})

describe('a picture of a file', () => {
  it('fills its part with a picture that the site serves, and asks no other site for one', () => {
    const picture = (value: string) => card(readFrame(`frame=\n\npicture=p\nclass=hidden square:flex h-full\nvalue=${value}\n`), 'square')
    expect(picture('/store/a/pictures/One.jpg')).toContain('<img src="/store/a/pictures/One.jpg" alt="" loading="lazy">')
    expect(picture('https://example.com/One.jpg')).not.toContain('<img')
  })
})

describe('the padding of a card', () => {
  const root = (classes: string, size: 'small' | 'wide') => card(readFrame(`frame=\nclass=${classes}\n\ntext=t\nvalue=Hi\n`), size).match(/class="f-root" style="([^"]*)"/)![1]

  it('is wider at the sides, but not on the smallest card', () => {
    expect(root('gap-inner', 'wide')).toMatch(/padding-top:13px;.*padding-left:22px/)
    expect(root('gap-inner', 'small')).toMatch(/padding-top:7px;.*padding-left:7px/)
  })

  it('gives way to the frame’s own, side by side', () => {
    const css = root('wide:px-3', 'wide')
    expect(css).toMatch(/padding-top:13px/)
    expect(css).toMatch(/padding-left:12px/)
    expect(css).not.toContain('22px')
  })
})
