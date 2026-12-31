import type { Caller } from '../access/access.ts'
import type { Config } from '../config.ts'
import { type Field, fieldsOf } from '../frame/lines.ts'
import { Refusal } from '../refusal.ts'
import type { SpotServer } from '../spot-server.ts'
import type { Spot } from '../spots/spot.ts'
import { BucketAddress } from './bucket-address.ts'
import { Bucket } from './bucket.ts'
import { Upload } from './upload.ts'

/** The most bytes that a bucket takes at once: 5 GB. */
const SIZE_LIMIT = 5 * 1024 ** 3

/** How long a link takes a file, in seconds; a file that has begun goes on after it. */
const SECONDS = 600

const TYPE = /^[\w.+-]+\/[\w.+-]+$/

/** The origin of each bucket that `config` names, whose address `env` holds. */
export const storagesOf = ({ files = {} }: Config, env: object): string[] =>
  [...new Set(Object.values(files).flatMap((variable) => BucketAddress.of((env as Record<string, string | undefined>)[variable])?.origin ?? []))]

/** The bucket that `spot` of `server` gets the files of people in, when it binds one. */
export function bucketOf({ config, env }: SpotServer, { facts: { files = {} } }: Spot): Bucket | undefined {
  const [name] = Object.values(files)
  return name === undefined ? undefined : Bucket.in(env, name, config.files?.[name] ?? '')
}

/**
 * Answers a member who asks to send a file as an input of an action: `fields` name the action as `arg`, the `input`, and the `name`, the `size` and the
 * `type` of the file. They get the `url` that takes exactly that file, the `headers` to send with it, and the text that the action takes as its input.
 */
export function uploadLink(server: SpotServer, caller: Caller, spot: Spot, body: string): Response {
  const fields = Object.fromEntries(fieldsOf(body).map(({ key, value }: Field) => [key, value]))
  const { arg: action = '', input = '' } = fields
  const size = /^\d{1,15}$/.test(fields.size ?? '') ? Number(fields.size) : Number.NaN
  if (caller.name === undefined) throw new Refusal('Only a member of this server can send a file. Sign in first.', 403)
  if (!server.access.allows(caller, spot.id, { action })) throw new Refusal(`You can't run ${spot.id}.${action} on this server.`, 403)
  if (!spot.takesFile(action, input)) throw new Refusal(`${action} of ${spot.id} takes no file as ${input}.`, 400)
  if (Number.isNaN(size)) throw new Refusal('The size is not a number of bytes.', 400)
  if (size > SIZE_LIMIT) throw new Refusal('This file is over 5 GB, the most a server takes.', 413)
  const bucket = bucketOf(server, spot)
  if (!bucket) throw new Refusal(`${spot.id} keeps no files.`, 400)
  const upload = new Upload(fields.name ?? '')
  const headers = { 'content-type': TYPE.test(fields.type ?? '') ? fields.type : 'application/octet-stream' }
  const url = bucket.address.link('PUT', Upload.path(spot.id, upload.id), { headers: { ...headers, 'content-length': String(size) }, seconds: SECONDS })
  return Response.json({ url, headers, file: upload.text }, { headers: { 'cache-control': 'no-store' } })
}
