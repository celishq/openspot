/** A key and its value, as one line writes them. */
export type Field = { key: string; value: string }

const read = (value: string) => value.replace(/\\(n|\\)/g, (_, kind) => (kind === 'n' ? '\n' : '\\'))

/** A value as a line writes it, its new lines and backslashes escaped. */
const written = (value: unknown) => String(value).replace(/\\/g, '\\\\').replace(/\n/g, '\\n')

/** The field that a `key=value` line writes, its value read back from its escapes; none when it writes none. */
export function fieldOf(line: string): Field | undefined {
  const equals = line.indexOf('=')
  return equals > 0 ? { key: line.slice(0, equals), value: read(line.slice(equals + 1)) } : undefined
}

/** The fields of a call's `key=value` lines. */
export const fieldsOf = (text: string): Field[] => text.split(/\r?\n/).flatMap((line) => fieldOf(line) ?? [])

/** The lines that write `fields`. */
export const linesOf = (fields: Field[]) => fields.map(({ key, value }) => `${key}=${written(value)}\n`).join('')

function blockOf(value: unknown): string {
  if (Array.isArray(value)) return value.map(blockOf).join('\n')
  const given = Object.entries(value ?? {}).filter(([, each]) => each !== undefined && each !== null)
  return linesOf(given.flatMap(([key, each]) => [each].flat().map((one) => ({ key, value: key === 'sheet' && Array.isArray(one) ? blockOf(one) : String(one) }))))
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
