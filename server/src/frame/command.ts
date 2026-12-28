/** The words of a command, split by the quotes and the backslashes of a shell. */
export function wordsOf(command: string): string[] {
  const words: string[] = []
  for (const [, ...parts] of command.matchAll(/((?:[^\s"'\\]|\\.|"(?:[^"\\]|\\.)*"|'[^']*')+)/g)) {
    words.push(parts[0].replace(/\\(.)|"((?:[^"\\]|\\.)*)"|'([^']*)'/g, (_, plain: string, double: string, single: string) => plain ?? single ?? double.replace(/\\(.)/g, '$1')))
  }
  return words
}

/** What a press does: it runs an action, moves to a sheet or back, or asks for what only the Mac app can do. */
export type Command =
  | { does: 'run'; action: string }
  | { does: 'push'; route: string; title?: string; query?: string; replaces: boolean }
  | { does: 'back'; toRoot: boolean }
  | { does: 'nothing' }

/** The command that the `action=` value `text` holds. */
export function commandOf(text: string): Command {
  const [first, second, ...rest] = wordsOf(text)
  if (first !== undefined && second === undefined) return { does: 'run', action: first }
  if (first !== 'route') return { does: 'nothing' }
  if (second === 'close') return { does: 'back', toRoot: true }
  if (second === 'back') return { does: 'back', toRoot: rest.includes('--root') }
  const after = (flag: string) => (rest.includes(flag) ? rest[rest.indexOf(flag) + 1] : undefined)
  return second === 'push' && rest.length ? { does: 'push', route: rest[0], title: after('--title'), query: after('--query'), replaces: rest.includes('--replace') } : { does: 'nothing' }
}
