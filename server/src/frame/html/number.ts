import { type Block, value, values } from '../blocks.ts'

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
