import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import type { Bucket } from '../../src/files/bucket.ts'
import { BucketRules } from '../../src/files/bucket-rules.ts'
import { drop, hasStorage, newBucket } from './storage.ts'

const MINE = '<CORSConfiguration><CORSRule><ID>mine</ID><AllowedOrigin>https://other.example.com</AllowedOrigin><AllowedMethod>GET</AllowedMethod></CORSRule></CORSConfiguration>'

describe.skipIf(!hasStorage)('the rules of a bucket', () => {
  let bucket: Bucket
  beforeAll(async () => {
    bucket = (await newBucket()).bucket
  })
  afterAll(() => drop(bucket))

  const allowed = async (origin: string, method = 'PUT') => {
    const link = bucket.address.link(method, 'a.pdf')
    const answer = await fetch(link, { method: 'OPTIONS', headers: { origin, 'access-control-request-method': method, 'access-control-request-headers': 'content-type' } })
    return answer.headers.get('access-control-allow-origin')
  }

  it('let each page of a server send files, once, beside the rules that were there', async () => {
    await bucket.send('PUT', '', { query: { cors: '' } }, MINE)
    const rules = new BucketRules(bucket)
    expect(await allowed('https://a.example.com')).toBeNull()
    expect(await rules.add('https://a.example.com')).toEqual(['it takes files from https://a.example.com', 'it deletes what no spot keeps after a day'])
    expect(await rules.add('https://b.example.com')).toEqual(['it takes files from https://b.example.com'])
    expect(await rules.add('https://a.example.com')).toEqual([])
    for (const origin of ['https://a.example.com', 'https://b.example.com']) expect(await allowed(origin)).toBe(origin)
    expect(await allowed('https://evil.example.com')).toBeNull()
    expect(await (await bucket.send('GET', '', { query: { cors: '' } })).text()).toContain('<ID>mine</ID>')
    expect(await (await bucket.send('GET', '', { query: { lifecycle: '' } })).text()).toMatch(/<Days>1<\/Days>[\s\S]*~uploads\//)
  })
})
