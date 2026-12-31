import { execFile } from 'node:child_process'
import { cpSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { promisify } from 'node:util'
import { afterEach, beforeEach, describe, expect, it } from 'vitest'
import { drop, hasStorage, newBucket } from './storage.ts'

const at = (path: string) => fileURLToPath(new URL(path, import.meta.url))
let folder: string
const files = (...words: string[]) => promisify(execFile)(process.execPath, [at('../../src/command.ts'), 'files', ...words], { cwd: folder }).then(({ stdout }) => stdout, ({ stderr }) => stderr as string)

beforeEach(() => {
  folder = mkdtempSync(join(tmpdir(), 'openspot-files-'))
  cpSync(at('fixture/team'), folder, { recursive: true })
  writeFileSync(join(folder, 'server.toml'), '[files]\nreceipts = { env = "RECEIPTS" }\n')
})
afterEach(() => rmSync(folder, { recursive: true, force: true }))

it('asks for the address of the server, and for that of a bucket that has none', async () => {
  expect(await files()).toContain('Which address do people open the server at?')
  expect(await files('--from', 'https://team.example.com')).toContain('The bucket receipts has no address. Set RECEIPTS')
})

describe.skipIf(!hasStorage)('the command that makes the buckets of a server ready', () => {
  it('adds the rules once, with the keys of .env', async () => {
    const { address, bucket } = await newBucket()
    writeFileSync(join(folder, '.env'), `RECEIPTS=${address}\n`)
    expect(await files('--from', 'https://team.example.com/board')).toBe('The bucket receipts is ready: it takes files from https://team.example.com, and it deletes what no spot keeps after a day.\n')
    expect(await files('--from', 'https://team.example.com')).toBe('The bucket receipts was ready already.\n')
    await drop(bucket)
  })
})
