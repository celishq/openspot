import { existsSync, mkdtempSync, rmSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { afterEach, beforeEach, expect, it } from 'vitest'
import { SelfHostedServer } from '../../src/self-hosted/self-hosted-server.ts'
import { membersOf, person } from '../../src/testing/person.ts'
import { SelfHostedHouse } from '../houses/self-hosted-house.ts'

const alice = person()
const team = fileURLToPath(new URL('fixture/team', import.meta.url))
const env = { DESK_KEY: 'k"1', SHOP: 'postgres://shop@localhost/shop' }
let temp: string
beforeEach(() => {
  temp = mkdtempSync(join(tmpdir(), 'openspot-server-'))
})
afterEach(() => rmSync(temp, { recursive: true, force: true }))

it('gives a spot its secret from the environment, and its limit', async () => {
  const house = new SelfHostedHouse(team, env)
  try {
    await house.start(`${membersOf({ alice })}[roles.member]\nmembers = ["alice"]\n`)
    const rings = []
    for (let ring = 0; ring < 11; ring++) rings.push((await house.run('desk', alice, 'arg=ring'))[1])
    const said = rings.map((ring) => /^title=(.*)$/m.exec(ring)?.[1])
    expect([said[0], said.includes('Too often')]).toEqual(['k"1', true])
  } finally {
    await house.stop()
  }
})

it('starts nothing when it is stopped while it builds, and leaves no config', async () => {
  const server = new SelfHostedServer(team, { listen: 'localhost:0', out: join(temp, 'out'), data: join(temp, 'data'), env: { ...process.env, ...env }, log: 'ignore' })
  const started = server.start()
  await server.stop()
  expect(await started).toBeUndefined()
  await server.ended()
  expect(existsSync(join(temp, 'out/config.capnp'))).toBe(false)
})
