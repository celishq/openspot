import { expect, it, vi } from 'vitest'
import { AddedFiles, type Way } from '../../src/page/spot/added-files.ts'

const file = (name: string, size = 4) => ({ name, size }) as File

/** Files whose sending each test ends by hand, by their names. */
function given(isWanted = () => true) {
  const ends: Record<string, { done: () => void; fail: (why: string) => void; hears: (sent: number) => boolean }> = {}
  const way: Way = (_, { name }, hears) => new Promise((done, reject) => {
    ends[name] = { done, fail: (why) => reject(new Error(why)), hears }
  })
  const files = new AddedFiles(async (field, { name }) => ({ url: '', headers: {}, file: `upload:${field}/${name}` }), () => {}, isWanted, way)
  const started = (name: string) => vi.waitFor(() => expect(ends[name]).toBeDefined())
  return { files, ends, started }
}

it('gives the action what was sent, a file in place of the one before or beside those of a list', async () => {
  const { files, ends, started } = given()
  files.add('receipt', [file('old')], false)
  files.add('receipt', [file('new'), file('extra')], false)
  files.add('photos', [file('a')], true)
  files.add('photos', [file('b')], true)
  for (const name of ['new', 'a', 'b']) await started(name)
  expect([files.inputs, files.coming.map(({ name }) => name)]).toEqual([{ receipt: [], photos: [] }, ['new', 'a', 'b']])
  for (const name of ['new', 'a', 'b']) ends[name].done()
  await files.settled()
  expect(files.inputs).toEqual({ receipt: ['upload:receipt/new'], photos: ['upload:photos/a', 'upload:photos/b'] })
  files.remove(files.shown.photos[0].id)
  expect(files.inputs.photos).toEqual(['upload:photos/b'])
})

it('says why a file failed, and sends it again', async () => {
  const { files, ends, started } = given()
  files.add('receipt', [file('a')], false)
  await started('a')
  ends.a.hears(0.5)
  expect(files.shown.receipt[0].state).toEqual({ is: 'coming', sent: 0.5 })
  ends.a.fail('It was not sent.')
  await files.settled()
  expect(files.failed).toMatchObject({ name: 'a', state: { is: 'failed', why: 'It was not sent.' } })
  delete ends.a
  files.send(files.shown.receipt[0].id)
  expect([files.failed, files.shown.receipt[0].state]).toEqual([undefined, { is: 'coming', sent: 0 }])
  await started('a')
  ends.a.done()
  await files.settled()
  expect(files.inputs).toEqual({ receipt: ['upload:receipt/a'] })
})

it('stops a file that was removed, or whose form is gone', async () => {
  let isThere = true
  const { files, ends, started } = given(() => isThere)
  files.add('photos', [file('a'), file('b')], true)
  await started('b')
  files.remove(files.shown.photos[0].id)
  expect([ends.a.hears(0.1), ends.b.hears(0.1)]).toEqual([false, true])
  isThere = false
  expect(ends.b.hears(0.2)).toBe(false)
})

it('waits no longer for a file that was removed while it was stuck', async () => {
  const { files, ends, started } = given()
  files.add('photos', [file('stuck'), file('b')], true)
  await started('b')
  const settled = files.settled()
  ends.b.done()
  await vi.waitFor(() => expect(files.coming.map(({ name }) => name)).toEqual(['stuck']))
  files.remove(files.shown.photos[0].id)
  await settled
  expect(files.inputs).toEqual({ photos: ['upload:photos/b'] })
})
