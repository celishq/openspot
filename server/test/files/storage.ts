import type { Bucket } from '../../src/files/bucket.ts'
import { Buckets } from '../../src/files/buckets.ts'

/** The address of a bucket of the storage that `compose.yaml` runs. */
const addressOf = (name: string) => `${process.env.STORAGE_URL}/${name}`

/** Whether the storage of the tests runs, as `STORAGE_URL` says. */
export const hasStorage = Boolean(process.env.STORAGE_URL)

/** A new bucket of the storage of the tests, with its address. */
export async function newBucket(): Promise<{ address: string; bucket: Bucket }> {
  const name = `test-${crypto.randomUUID()}`
  const address = addressOf(name)
  const bucket = new Buckets({ receipts: 'RECEIPTS' }, { RECEIPTS: address }).named('receipts')
  await bucket.send('PUT', '')
  return { address, bucket }
}

/** Deletes `bucket` with all that it holds. */
export async function drop(bucket: Bucket): Promise<void> {
  for (const { path } of await bucket.list('')) await bucket.delete(path)
  await bucket.send('DELETE', '')
}
