import { createHash } from 'node:crypto'
import type { Bucket } from './bucket.ts'
import { UPLOADS } from './upload.ts'

const CLEANUP = 'openspot-uploads'

const uploadsFrom = (origin: string) => `<CORSRule><ID>openspot ${origin}</ID><AllowedOrigin>${origin}</AllowedOrigin><AllowedMethod>PUT</AllowedMethod><AllowedHeader>content-type</AllowedHeader><MaxAgeSeconds>3600</MaxAgeSeconds></CORSRule>`

const EACH_DAY = `<Rule><ID>${CLEANUP}</ID><Filter><Prefix>${UPLOADS}</Prefix></Filter><Status>Enabled</Status><Expiration><Days>1</Days></Expiration></Rule>`

/** The rules of a bucket that the files of people need: a browser may send them from the page of a server, and what no spot keeps goes after a day. */
export class BucketRules {
  private readonly bucket: Bucket

  constructor(bucket: Bucket) {
    this.bucket = bucket
  }

  /** Adds each rule that the bucket lacks for a page at `origin`, beside the rules it has, and says what it added. */
  async add(origin: string): Promise<string[]> {
    const isAllowed = await this.has('cors', 'CORSConfiguration', `openspot ${origin}`, uploadsFrom(origin))
    const isCleaned = await this.has('lifecycle', 'LifecycleConfiguration', CLEANUP, EACH_DAY)
    return [...(isAllowed ? [] : [`it takes files from ${origin}`]), ...(isCleaned ? [] : ['it deletes what no spot keeps after a day'])]
  }

  /** Whether the bucket had the rule `id` in its `kind` of rules, to which `rule` is added when it hadn't. */
  private async has(kind: string, root: string, id: string, rule: string): Promise<boolean> {
    const query = { [kind]: '' }
    const read = await this.bucket.send('GET', '', { query }, undefined, [404])
    const said = await read.text()
    if (read.ok && said.includes(`<ID>${id}</ID>`)) return true
    const end = `</${root}>`
    const rules = read.ok && said.includes(end) ? said.replace(end, `${rule}${end}`) : `<${root} xmlns="http://s3.amazonaws.com/doc/2006-03-01/">${rule}${end}`
    await this.bucket.send('PUT', '', { query, headers: { 'content-md5': createHash('md5').update(rules).digest('base64') } }, rules)
    return false
  }
}
