import { type Block, value, values } from '../blocks.ts'
import { escaped } from './escaped.ts'
import { toneColour } from './words.ts'

const RING_GAP = 0.012

const TONES: Record<string, string> = { accent: 'var(--f-accent)', good: 'var(--f-good)', warn: 'var(--f-warn)', bad: 'var(--f-bad)' }

/** A colour a frame names, such as accent or #1BADF8, as CSS. */
export const colourOf = (text?: string) => (text === undefined ? undefined : TONES[text] ?? (/^#[0-9a-f]{6}$/i.test(text) ? text : undefined))

/** The reading of a number part: what it shows, its unit, its points and the shares of its parts. */
export function reading(block: Block) {
  const series = block.fields[0].key === 'series' || value(block, 'variant') === 'series'
  const pieces = block.children.filter((child) => child.fields[0].key === 'part' || child.fields[0].key === 'number')
  const points = values(block, 'value')
  const line = points.length > 1 ? points.join(',') : points[0]
  const lines = series ? (line ?? '').split(',').map((text) => text.trim()) : pieces.length ? pieces.map((piece) => value(piece, 'value') ?? '') : (line ?? '').split(',').map((text) => text.trim())
  const numbers = lines.map((text) => (text !== '' && Number.isFinite(Number(text)) ? Number(text) : undefined))
  const unit = value(block, 'unit')
  const max = Number(value(block, 'max')) || undefined
  const split = !series && lines.length > 1
  const display = block.fields.filter((field) => field.key === 'display').at(-1)?.value
  const sum = split && numbers.every((number) => number !== undefined) ? String(numbers.reduce((total, number) => total! + number!, 0)) : undefined
  const shown = display ?? sum ?? [...lines].reverse().find((text) => text !== '' && Number.isFinite(Number(text))) ?? lines.at(-1) ?? ''
  const written = (text: string) => (!unit || !text || text.includes(unit) ? text : `${text}${/^\p{L}/u.test(unit) ? ' ' : ''}${unit}`)
  const whole = max ?? (split ? numbers.reduce<number>((total, number) => total + (number ?? 0), 0) : 0)
  const colours = (value(block, 'color') ?? '').split(',').map((text) => text.trim())
  const shades = [1, 0.68, 0.45, 0.28]
  let used = 0
  const parts = series ? [] : lines.map((text, index) => {
    const piece = pieces[index]
    const share = whole > 0 ? Math.min(Math.max((numbers[index] ?? 0) / whole, 0), 1 - used) : 0
    const from = used
    used += share
    const named = colourOf(piece && value(piece, 'color')) ?? colourOf(colours[index])
    return {
      title: piece && (value(piece, 'title') ?? piece.fields[0].value), text: (piece && value(piece, 'display')) ?? written(text),
      colour: named ?? (split ? 'var(--f-accent)' : undefined), from, share, strength: !named && split ? shades[Math.min(index, 3)] : 1,
    }
  })
  const top = max ?? Math.max(0, ...numbers.filter((number): number is number => number !== undefined))
  const scaled = numbers.map((number) => (number === undefined ? undefined : top > 0 ? Math.min(Math.max(number / top, 0), 1) : 0))
  const fill = !series && (max !== undefined || parts.length > 1) && parts.length ? parts.at(-1)!.from + parts.at(-1)!.share : undefined
  return { text: written(shown), unit, parts, scaled, fill, series, look: series ? 'stat' : value(block, 'variant') ?? value(block, 'type') ?? 'stat' }
}

/** A number's words with its unit in the secondary ink. */
function figure(text: string, unit?: string): string {
  const at = unit ? text.lastIndexOf(unit) : -1
  if (!unit || at < 0) return escaped(text)
  return `${escaped(text.slice(0, at))}<span class="f-unit">${escaped(unit)}</span>${escaped(text.slice(at + unit.length))}`
}

/** The parts of a meter: a share of the whole each, in its colour. */
function meter(read: ReturnType<typeof reading>, tint: string) {
  if (read.parts.length > 1) return read.parts.map((part) => ({ from: part.from, to: part.from + part.share, colour: part.colour ? `color-mix(in srgb, ${part.colour} ${part.strength * 100}%, transparent)` : tint }))
  return read.fill === undefined ? [] : [{ from: 0, to: read.fill, colour: read.parts[0]?.colour ?? tint }]
}

/** A ring of a meter's parts around a track, each arc a share of the circle with a gap before the next. */
function ring(parts: { from: number; to: number; colour: string }[]): string {
  const share = (amount: number) => Math.round(amount * 10000) / 100
  const arcs = parts.map((part) => {
    const to = parts.length > 1 ? Math.max(part.from, part.to - RING_GAP) : part.to
    return `<circle class="f-arc" pathLength="100" stroke="${part.colour}" stroke-dasharray="${share(Math.max(to - part.from, 0))} 100" stroke-dashoffset="-${share(part.from)}"${parts.length > 1 ? '' : ' stroke-linecap="round"'} cx="50%" cy="50%" r="50%"/>`
  }).join('')
  return `<svg class="f-ring"><circle class="f-track" cx="50%" cy="50%" r="50%"/>${arcs}</svg>`
}

/** The bars of a series, the newest at the right and full, the older ones faded. */
export function trend(points: (number | undefined)[], colour: string): string {
  const bars = points.slice(-40).map((point, index, shown) => point === undefined ? '<i class="f-gap"></i>'
    : `<i style="height:max(${point * 100}%,3px);background:${colour};opacity:${index === shown.length - 1 ? 1 : 0.4}"></i>`).join('')
  return `<span class="f-trend">${bars}</span>`
}

/** A number part as a stat, a ring, a bar, a list or a series. */
export function number(block: Block, height?: number): string {
  const read = reading(block)
  const tint = toneColour(value(block, 'tone')) ?? 'var(--f-ink)'
  const title = value(block, 'title')
  const detail = value(block, 'detail')
  const label = title ? `<span class="f-small">${escaped(title)}</span>` : ''
  const shown = figure(read.text, read.unit)
  const parts = meter(read, tint)
  const colourBar = colourOf(value(block, 'color')?.split(',')[0])
  if (read.series) {
    return `<span class="f-number f-series">${label}<span class="f-metric">${shown}</span>${detail ? `<span class="f-detail">${escaped(detail)}</span>` : ''}${trend(read.scaled, tint)}</span>`
  }
  if (read.look === 'ring') {
    const named = (where: string) => (title ? `<span class="f-small f-ring-${where}">${escaped(title)}</span>` : '')
    return `<span class="f-number f-ringed">${named('head')}<span class="f-ring-face"><span class="f-ring-disc">${ring(parts)}<span class="f-ring-value"><span class="f-figure">${shown}</span>${detail ? `<span class="f-small">${escaped(detail)}</span>` : ''}</span></span></span>${named('foot')}</span>`
  }
  if (read.look === 'bar') {
    const line = `<span class="f-bar">${parts.map((part, index) => `<i style="left:${part.from * 100}%;width:calc(${(part.to - part.from) * 100}%${parts.length > 1 && index < parts.length - 1 ? ' - var(--f-bar-gap)' : ''});background:${part.colour}"></i>`).join('')}</span>`
    const headed = title !== undefined || read.text !== ''
    const head = headed ? `<span class="f-bar-head">${label}<span class="f-grow"></span><span class="f-value">${shown}</span></span>` : ''
    const toned = toneColour(value(block, 'tone'))
    const under = detail ? `<span class="f-detail f-bar-detail${headed ? ' f-after-head' : ''}"${toned ? ` style="color:${toned}"` : ''}>${escaped(detail)}</span>` : ''
    return `<span class="f-number f-barred"><span class="f-bar-line">${head}${line}</span>${under}</span>`
  }
  if (read.look === 'list') {
    return `<span class="f-number f-listed">${read.parts.map((part, index) => `<span class="f-list-line"><i style="background:${parts[index]?.colour ?? tint}"></i><span class="f-list-title">${escaped(part.title ?? '')}</span><span class="f-grow"></span><span class="f-tabular f-secondary">${escaped(part.text)}</span></span>`).join('')}</span>`
  }
  const size = title === undefined && height ? Math.round(height * 0.8) : 28
  const fit = Math.round(10000 / (Math.max(read.text.length, 1) * 0.62)) / 100
  const stat = `<span class="f-stat" style="font-size:max(${size / 2}px,min(${size}px,${fit}cqi))">${shown}</span>${title ? `<span class="f-detail">${escaped(title)}</span>` : ''}`
  return `<span class="f-number f-stated">${colourBar ? `<i class="f-colour-bar" style="background:${colourBar}"></i>` : ''}<span class="f-words">${stat}</span></span>`
}
