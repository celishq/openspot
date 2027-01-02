import { type Block, id, value, word } from './blocks.ts'
import { PageSections } from './page-sections.ts'

const OFFERED = 'hides'

const isLoading = (block: Block) => value(block, 'loading') === 'true'

/** The page `shown` with what has `come` of its newer one. A section that has come takes the place of the old one, and one that loads keeps its old rows; a row still offers what it did until all has come. */
export function inParts(shown: Block[], come: Block[]): Block[] {
  const known = new Map(shown.map((block) => [id(block), block]))
  const [old, next] = [new PageSections(shown), new PageSections(come)]
  const without = (block: Block) => block.fields.filter(({ key }) => key !== OFFERED)
  const offering = (block: Block): Block => {
    const before = known.get(id(block))
    return before ? { ...block, fields: [...without(block), ...before.fields.filter(({ key }) => key === OFFERED)] } : block
  }
  const sections = next.all.flatMap((section) => (section.some(isLoading) && old.named(id(section[0]))) || section.map(offering))
  const rest = next.others.filter((block) => word(block) !== 'frame' && !isLoading(block)).map((block) => (known.has(id(block)) ? { ...block, fields: without(block) } : block))
  return [...(next.all.length ? old.replaced(sections) : shown), ...rest]
}
