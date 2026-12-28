import { type Block, blocks, value } from '../draw/blocks.ts'
import { written } from '../../frame/lines.ts'

/** The time from `now` until `end`, both in milliseconds, such as 3:42 or 1:03:42; 0:00 when it has passed. */
export function left(end: number, now: number): string {
  const seconds = Math.max(0, Math.ceil((end - now) / 1000))
  const [hours, minutes, rest] = [Math.floor(seconds / 3600), Math.floor(seconds / 60) % 60, seconds % 60]
  const two = (part: number) => String(part).padStart(2, '0')
  return hours ? `${hours}:${two(minutes)}:${two(rest)}` : `${minutes}:${two(rest)}`
}

const counts = (block: Block) => ['text', 'number'].includes(block.fields[0].key) && value(block, 'until') !== undefined

/** Whether a part of the frame `text` counts down. */
export const countsDown = (text: string) => text.includes('until=') && blocks(text).some(counts)

/** The frame `text` with the time left at `now` as the value of each part that counts down. */
export function counted(text: string, now: number): string {
  if (!countsDown(text)) return text
  return blocks(text).map((block) => {
    const end = Date.parse(value(block, 'until') ?? '')
    const fields = !counts(block) || Number.isNaN(end) ? block.fields : [...block.fields.filter(({ key }) => key !== 'value'), { key: block.fields[0].key === 'text' ? 'value' : 'display', value: left(end, now) }]
    return fields.map((field) => `${field.key}=${written(field.value)}\n`).join('')
  }).join('\n')
}
