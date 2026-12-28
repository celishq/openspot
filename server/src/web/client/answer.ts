import { blocks, value } from '../draw/blocks.ts'

/** What a spot answered: a frame or a form to draw, the outputs of an action, why it failed, or nothing. */
export type Answer = { kind: 'frame' | 'form' | 'out' | 'nothing'; text: string } | { kind: 'error'; text: string; link?: string }

const REPLACES = /^(frame|form|error|out)=/

/** The answer that the lines `text` hold. Of several frames, each that starts with `frame=` replaces those before it, and any other adds to them. */
export function answerOf(text: string): Answer {
  const frames = text.split(/^---\r?$/m).map((each) => each.replace(/^\s*\n/, '')).filter((each) => each.trim() !== '')
  const last = frames.reduce((shown, next) => (REPLACES.test(next) || !shown ? next : `${shown.trimEnd()}\n\n${next}`), '')
  if (!last) return { kind: 'nothing', text: '' }
  const [word] = REPLACES.exec(last)?.slice(1) ?? ['frame']
  if (word === 'error') {
    const [head] = blocks(last)
    return { kind: 'error', text: value(head, 'error') ?? 'It failed and gave no reason.', link: blocks(last).map((block) => value(block, 'link')).find(Boolean) }
  }
  return { kind: word as 'frame' | 'form' | 'out', text: REPLACES.test(last) ? last : `frame=\n\n${last}` }
}
