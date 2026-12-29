import { describe, expect, it } from 'vitest'
import { Access, type Caller } from '../../src/access/access.ts'
import { Approval } from '../../src/jobs/approval.ts'
import type { JobRecord } from '../../src/jobs/job-records.ts'

const job: JobRecord = { id: 'a', spot: 'support', name: 'large-refund', title: 'Refund', action: 'refund', asker: 'alice', input: '{}', state: 'waiting', started: 0, changed: 0, round: 2, approval: 'approve' }
const roles = { support: { members: ['alice', 'bob'], can: ['support'] }, manager: { members: ['maria', 'alice'], can: ['support.approve'] } }
const access = new Access({ members: { alice: 'a', bob: 'b', maria: 'c' }, roles, settings: {} })
const as = (name?: string, of = job) => new Approval(of, (name === undefined ? access.caller() : access.member(name)) as Caller, access)
const says = (answer: string, more: Record<string, unknown> = {}) => ({ 'openspot.item.data.answer': answer, 'openspot.item.data.round': '2', ...more })

describe('who may answer a job that waits', () => {
  it('is one whose role names its approval, but never the one who asked', () => {
    expect(as('maria').answerOf(says('approve'))).toEqual({ by: 'maria', says: 'approve', round: 2 })
    for (const one of ['approve', 'reject']) expect(() => as('alice').answerOf(says(one))).toThrow("You can't answer your own request.")
    expect(() => as('bob').answerOf(says('approve'))).toThrow("You can't answer this request.")
    expect(() => as('maria', { ...job, approval: undefined }).answerOf(says('approve'))).toThrow("You can't answer this request.")
  })

  it('is only the one who asked, to withdraw it', () => {
    expect(as('alice').answerOf(says('withdraw'))).toMatchObject({ by: 'alice', says: 'withdraw' })
    expect(() => as('maria').answerOf(says('withdraw'))).toThrow('Only alice can withdraw this request.')
  })

  it('is nobody who has no name, and shows them nothing', () => {
    expect(() => as().answerOf(says('approve'))).toThrow()
    expect([as().isSeen, as('bob').isSeen, as('alice').isSeen, as('maria').isSeen]).toEqual([false, false, true, true])
  })

  it('needs a reason to reject', () => {
    expect(as('maria').answerOf(says('reject', { reason: '  ' }))).toBeUndefined()
    expect(as('maria').answerOf({ reason: 'Too late' })).toEqual({ by: 'maria', says: 'reject', round: 2, reason: 'Too late' })
  })
})
