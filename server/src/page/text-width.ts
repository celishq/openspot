import type { Measure } from './spot/column-widths.ts'

let pen: CanvasRenderingContext2D | null | undefined

/** Measures text in the font of a table, each digit as wide as every other. */
export const textWidth: Measure = (text, isTitle) => {
  pen ??= document.createElement('canvas').getContext('2d')
  if (!pen) return 0
  pen.font = `${isTitle ? '600 11px' : '13px'} -apple-system, system-ui, sans-serif`
  return Math.ceil(pen.measureText(text.replace(/\d/g, '0')).width) + 3
}
