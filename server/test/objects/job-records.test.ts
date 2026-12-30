import { env } from 'cloudflare:test'
import { beforeEach, expect, it } from 'vitest'
import type { JobRecords } from '../../src/jobs/job-records.ts'

const DAY = 86_400_000
const START = 1_000 * DAY
const refund = { id: 'a', spot: 'support', name: 'large-refund', title: 'Refund', action: 'refund', asker: 'alice', input: '{"order":"1"}' }
let book: DurableObjectStub<JobRecords>
let count = 0

beforeEach(() => {
  const books = env.JOB_RECORDS as DurableObjectNamespace<JobRecords>
  book = books.get(books.idFromName(`book-${count++}`))
})

const waiting = async (due: number) => {
  await book.start(refund, false, START)
  await book.wait('a', { approval: 'approve', shown: '{}', due })
}

it('counts one of two answers that come at once', async () => {
  await waiting(START + DAY)
  const answers = await Promise.all(['maria', 'omar'].map((by) => book.judge('a', { by, says: 'approve', round: 1 }, START + 1)))
  expect(answers.filter((answer) => 'job' in answer)).toHaveLength(1)
})

it('takes no answer from the time it is due, and one just before', async () => {
  await waiting(START + DAY)
  expect(await book.judge('a', { by: 'maria', says: 'approve', round: 1 }, START + DAY)).toEqual({ status: 409, error: 'This request expired.' })
  expect(await book.judge('a', { by: 'maria', says: 'approve', round: 1 }, START + DAY - 1)).toMatchObject({ job: { state: 'running', judge: 'maria' } })
})

it('is a new job for another input, another person, or once the first ended', async () => {
  await book.start(refund, false, START)
  expect((await book.start({ ...refund, id: 'b' }, false, START)).isNew).toBe(false)
  expect((await book.start({ ...refund, id: 'c', input: '{"order":"2"}' }, false, START)).isNew).toBe(true)
  expect((await book.start({ ...refund, id: 'd', asker: 'bob' }, false, START)).isNew).toBe(true)
  await book.end('a')
  expect((await book.start({ ...refund, id: 'e' }, false, START)).isNew).toBe(true)
})

it('is one job for each id that it may start once, whatever its input, also after it ended', async () => {
  await book.start(refund, true, START)
  expect((await book.start({ ...refund, id: 'b' }, true, START)).isNew).toBe(true)
  await book.end('a')
  expect(await book.start({ ...refund, input: '{}' }, true, START)).toMatchObject({ isNew: false, job: { id: 'a', state: 'done' } })
})

it('forgets a job 30 days after it ended, and none that waits', async () => {
  await waiting(START + 90 * DAY)
  await book.start({ ...refund, id: 'done', input: '{}' }, false, START)
  const { changed } = (await book.end('done')) ?? { changed: 0 }
  await book.start({ ...refund, id: 'next', input: '[]' }, false, changed + 31 * DAY)
  expect((await book.list('support')).map(({ id }) => id).sort()).toEqual(['a', 'next'])
})

it('gives a call that waits the job as soon as it waits for a person, and what it is when the time is over', async () => {
  await book.start(refund, false, START)
  const held = book.settled('a', 60_000)
  await book.wait('a', { approval: 'approve', shown: '{}', due: START })
  expect(await held).toMatchObject({ state: 'waiting' })
  await book.start({ ...refund, id: 'slow', input: '{}' }, false, START)
  expect(await book.settled('slow', 20)).toMatchObject({ state: 'running' })
})
