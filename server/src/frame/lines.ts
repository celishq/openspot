export type Field = { key: string; value: string }

const read = (value: string) => value.replace(/\\(n|\\)/g, (_, kind) => (kind === 'n' ? '\n' : '\\'))

/** A value as a line writes it, its new lines and backslashes escaped. */
export const written = (value: unknown) => String(value).replace(/\\/g, '\\\\').replace(/\n/g, '\\n')

/** The `key=value` lines of a call, each value read back from its escapes. */
export function fieldsOf(text: string): Field[] {
  return text.split(/\r?\n/).flatMap((line) => {
    const equals = line.indexOf('=')
    return equals > 0 ? [{ key: line.slice(0, equals), value: read(line.slice(equals + 1)) }] : []
  })
}

function blockOf(value: unknown): string {
  if (Array.isArray(value)) return value.map(blockOf).join('\n')
  return Object.entries(value ?? {})
    .filter(([, each]) => each !== undefined && each !== null)
    .flatMap(([key, each]) => (Array.isArray(each) ? each : [each]).map((one) => `${key}=${written(one)}\n`))
    .join('')
}

/** What a spot's function returned, as the lines that Openspot's own JavaScript runtime prints for it. */
export function frameOf(value: unknown): string {
  if (value === undefined || value === null) return ''
  if (typeof value === 'string') return value
  if (typeof value === 'boolean') return value ? 'true' : ''
  return Array.isArray(value) ? blockOf(value) : `out=\n${blockOf(value)}`
}

/** The frame that says why a call failed. */
export function errorOf(reason: unknown): string {
  return `error=${written(reason instanceof Error ? reason.message : reason)}\n`
}
