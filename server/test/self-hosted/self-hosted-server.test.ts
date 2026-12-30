import { afterEach, expect, it, vi } from 'vitest'
import { person } from '../../src/testing/person.ts'
import { SelfHostedHouse } from './house.ts'

const [alice, maria] = [person(), person()]
let house: SelfHostedHouse
afterEach(() => house.stop())

it('goes on with a job after its process is killed while the job waits', async () => {
  house = new SelfHostedHouse('jobs/fixture/tasks', { alice, maria })
  await house.start()
  const id = /^item=(.+)$/m.exec(await house.run('tasks', alice, 'arg=go', 'input.job=twice'))?.[1]
  const agree = (round: number) => house.run('tasks', maria, 'arg=agree', `input.openspot.route=job/${id}`, 'input.openspot.item.data.answer=approve', `input.openspot.item.data.round=${round}`)
  const page = () => house.run('tasks', alice, 'arg=show', `input.openspot.route=job/${id}`)
  expect(await page()).toContain('detail=first')
  await house.crash()
  await expect(fetch(house.origin)).rejects.toThrow()
  await house.start()
  await agree(1)
  await vi.waitFor(async () => expect(await page()).toContain('detail=second'), { timeout: 8000, interval: 200 })
  expect(await agree(2)).toContain('detail=Done')
})

it('gives a spot its secret from the environment, and its limit', async () => {
  house = new SelfHostedHouse('self-hosted/fixture/team', { alice }, { DESK_KEY: 'k"1', SHOP: 'postgres://shop@localhost/shop' })
  await house.start()
  const rings = []
  for (let ring = 0; ring < 11; ring++) rings.push(await house.run('desk', alice, 'arg=ring'))
  const said = rings.map((ring) => /^title=(.*)$/m.exec(ring)?.[1])
  expect([said[0], said.includes('Too often')]).toEqual(['k"1', true])
})
