import type { NostrEvent } from './event.ts'

/** A NIP-01 subscription filter. */
export type Filter = {
  ids?: string[]
  authors?: string[]
  kinds?: number[]
  since?: number
  until?: number
  limit?: number
  [tag: `#${string}`]: string[]
}

const TAG_KEY = /^#[a-zA-Z]$/
const strings = (value: unknown) => Array.isArray(value) && value.every((item) => typeof item === 'string')

/** Whether the value is a filter this relay reads. */
export function isFilter(value: unknown): value is Filter {
  if (typeof value !== 'object' || value === null || Array.isArray(value)) return false
  return Object.entries(value).every(([key, item]) => {
    if (key === 'ids' || key === 'authors') return strings(item)
    if (key === 'kinds') return Array.isArray(item) && item.every(Number.isInteger)
    if (key === 'since' || key === 'until') return Number.isInteger(item)
    if (key === 'limit') return Number.isInteger(item) && (item as number) >= 0
    if (TAG_KEY.test(key)) return strings(item)
    return true
  })
}

/** The single-letter tag conditions of a filter, as `[name, values]`. */
export function tagFilters(filter: Filter): [string, string[]][] {
  return Object.entries(filter)
    .filter(([key]) => TAG_KEY.test(key))
    .map(([key, values]) => [key.slice(1), values as string[]])
}

/** Whether the event passes every condition of the filter. */
export function matches(event: NostrEvent, filter: Filter): boolean {
  if (filter.ids && !filter.ids.includes(event.id)) return false
  if (filter.authors && !filter.authors.includes(event.pubkey)) return false
  if (filter.kinds && !filter.kinds.includes(event.kind)) return false
  if (filter.since !== undefined && event.created_at < filter.since) return false
  if (filter.until !== undefined && event.created_at > filter.until) return false
  return tagFilters(filter).every(([name, values]) => event.tags.some((tag) => tag[0] === name && values.includes(tag[1])))
}
