import { errorOf, type Field } from '../frame/lines.ts'
import { type Refusal, refusalOf } from '../refusal.ts'
import { PARTS } from '../spots/spot-toml.ts'
import { textAnswer } from '../text-answer.ts'

/** Takes a frame that a later one replaces. */
export type Soon = (frame: string) => void

/** Whether the lines `fields` of a call ask for a sheet in parts. */
const isInParts = (fields: Field[]) => fields.some(({ key, value }) => key === `input.${PARTS}` && value === 'true')

/** A body with the frame `first`, then the one that replaces it once `last` has come. */
const framesOf = (first: string, last: Promise<string>) => new ReadableStream<Uint8Array>({
  async start(body) {
    const write = (text: string) => body.enqueue(new TextEncoder().encode(text))
    write(`${first}\n---\n`)
    write(await last)
    body.close()
  },
})

/** The frame that `run` gives; one that it gives before is sent at once, when the call asks for parts. */
async function framed(run: (soon?: Soon) => Promise<string>, fields: Field[]): Promise<Response> {
  if (!isInParts(fields)) return textAnswer(await run())
  let soon: Soon = () => undefined
  const early = new Promise<string>((resolve) => { soon = resolve })
  const whole = run((frame) => soon(frame))
  const first = await Promise.race([whole.then((frame) => ({ frame, isWhole: true })), early.then((frame) => ({ frame, isWhole: false }))])
  return textAnswer(first.isWhole ? first.frame : framesOf(first.frame, whole.catch(errorOf)))
}

/** What a call with the lines `fields` answers: the sheet that `run` gives, or why it gave none, with the `fault` of the signature when the caller may not. */
export async function sheetAnswer(run: (soon?: Soon) => Promise<string>, fields: Field[], fault?: Refusal): Promise<Response> {
  try {
    return await framed(run, fields)
  } catch (error) {
    const why = refusalOf(error)
    return why ? ((why.status === 403 && fault) || why).answer() : textAnswer(errorOf(error))
  }
}
