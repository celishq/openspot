import { env, runInDurableObject } from 'cloudflare:test'
import { beforeEach, describe, expect, it } from 'vitest'
import type { AutomaticRuns } from '../../src/automatic/automatic-runs.ts'
import type { Run } from '../../src/automatic/run-list.ts'
import { build, nights } from './worker.ts'

const LINE = '0 2 * * *'
const HOUR = 3_600_000
const NOON = Date.parse('2030-01-10T12:00:00Z')
const TWO = Date.parse('2030-01-11T02:00:00Z')
let runs: DurableObjectStub<AutomaticRuns>
let count = 0

beforeEach(() => {
  const all = env.RUNS as DurableObjectNamespace<AutomaticRuns>
  runs = all.get(all.idFromName(`runs-${count++}`))
  nights.heard = []
  nights.work = async () => {}
  build.served.nights.schedule = [LINE]
  build.config.timezone = undefined
})

const due = async () => (await runs.lines()).map((line) => new Date(line.due).toISOString().slice(0, 16))
const kept = () => runs.last(['schedule', 'webhook'], 1000)
const alarm = () => runInDurableObject(runs, (_, { storage }) => storage.getAlarm())
/** Leaves the run `more` as a server that stopped in its middle does. */
const leave = (more: Partial<Run>) => runs.keep({ id: 'left', word: 'schedule', state: 'running', started: TWO, cron: LINE, due: TWO, tries: 1, ...more })

describe('the clock of a spot', () => {
  it('rings at the next time of its line, and then at the one after', async () => {
    await runs.arm('nights', NOON)
    expect([await due(), await alarm()]).toEqual([['2030-01-11T02:00'], TWO])
    await runs.ring(TWO - 1)
    expect(nights.heard).toEqual([])
    await runs.ring(TWO)
    expect(nights.heard).toMatchObject([{ 'openspot.cron': LINE, 'openspot.late': 0, caller: { name: 'spot:nights', spot: 'nights' } }])
    expect(await due()).toEqual(['2030-01-12T02:00'])
    await runs.ring(TWO + 1)
    expect(nights.heard).toHaveLength(1)
  })

  it('keeps a time that passed while the server was away, and runs it once', async () => {
    await runs.arm('nights', NOON)
    await runs.arm('nights', TWO + 50 * HOUR)
    expect(await alarm()).toBe(TWO)
    await runs.ring(TWO + 50 * HOUR)
    expect(nights.heard).toHaveLength(1)
    expect(await due()).toEqual(['2030-01-14T02:00'])
  })

  it('takes a line that changed, and one in another time zone, from now on', async () => {
    await runs.arm('nights', NOON)
    build.config.timezone = 'Europe/Berlin'
    await runs.arm('nights', NOON)
    expect(await due()).toEqual(['2030-01-11T01:00'])
    build.served.nights.schedule = ['0 4 * * *']
    await runs.arm('nights', NOON)
    expect(await due()).toEqual(['2030-01-11T03:00'])
    build.served.nights.schedule = undefined
    await runs.arm('nights', NOON)
    expect([await due(), await alarm()]).toEqual([[], null])
  })
})

describe('a run', () => {
  it('that fails says why, and rings again at its next time', async () => {
    nights.work = async () => {
      throw new Error('The shop is closed.')
    }
    await runs.arm('nights', NOON)
    await runs.ring(TWO)
    expect(await kept()).toMatchObject([{ state: 'failed', error: 'The shop is closed.', cron: LINE }])
    expect(await due()).toEqual(['2030-01-12T02:00'])
  })

  it('that the server stopped in the middle of runs again with the same id, and fails after three times', async () => {
    await runs.arm('nights', TWO)
    await leave({})
    await runs.ring(TWO + 1)
    expect(nights.heard).toMatchObject([{ id: 'left' }])
    expect(await kept()).toMatchObject([{ id: 'left', state: 'done', tries: 2 }])
    await leave({ tries: 3 })
    await runs.ring(TWO + 2)
    expect(nights.heard).toHaveLength(1)
    expect(await kept()).toMatchObject([{ state: 'failed', error: 'The server stopped each time while this ran.' }])
  })

  it('of a spot with no such function says so', async () => {
    await runs.arm('nothing', NOON)
    await runs.ring(TWO)
    expect(await kept()).toMatchObject([{ state: 'failed', error: 'nothing has no function schedule.' }])
  })

  it('starts when a member presses Run Now, one at a time, and keeps who did', async () => {
    nights.work = () => new Promise((resolve) => setTimeout(resolve, 300))
    const first = await runs.runNow('nights', LINE, 'maria', 50)
    expect(first).toMatchObject({ state: 'running', by: 'maria' })
    expect((await runs.runNow('nights', LINE, 'maria', 50))?.id).toBe(first?.id)
    await expect.poll(async () => (await kept()).map(({ state }) => state)).toEqual(['done'])
    expect(nights.heard).toHaveLength(1)
    expect(await runs.runNow('nights', '1 1 * * *', 'maria', 50)).toBeUndefined()
  })

  it('is one of the last hundred of its word that ended as it did', async () => {
    const hook = (id: string, started: number, state: Run['state']) => runs.keep({ id, word: 'webhook', state, started, tries: 1 })
    await hook('broken', 0, 'failed')
    for (let index = 1; index <= 105; index++) await hook(`junk-${index}`, index, 'refused')
    await leave({ state: 'done' })
    const ids = (await kept()).map(({ id }) => id)
    expect([ids.length, ids[0], ids.at(-2), ids.at(-1)]).toEqual([102, 'left', 'junk-6', 'broken'])
    expect((await runs.last(['webhook'], 2)).map(({ id }) => id)).toEqual(['junk-105', 'junk-104', 'broken'])
  })
})
