import { expect, it } from 'vitest'
import { Grant } from '../../src/host/access/grant.ts'

it('opens a spot and allows a word of it, by what it names', () => {
  const read = (text: string) => {
    const grant = new Grant(text)
    return [grant.opens('stripe'), grant.allows('stripe', 'show'), grant.allows('stripe', 'refund'), grant.opens('support'), grant.allows('support', 'refund')]
  }
  expect(read('*')).toEqual([true, true, true, true, true])
  for (const whole of ['stripe', 'stripe.*']) expect(read(whole)).toEqual([true, true, true, false, false])
  expect(read('stripe.refund')).toEqual([true, false, true, false, false])
  expect(['*', 'stripe', 'stripe.*', 'stripe.refund', 'support.refund'].map((text) => new Grant(text).names('stripe', 'refund'))).toEqual([true, false, false, true, false])
  for (const near of ['strip', 'stripes', 'stripes.refund', '']) expect(read(near)).toEqual([false, false, false, false, false])
})
