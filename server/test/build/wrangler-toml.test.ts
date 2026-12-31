import { spawnSync } from 'node:child_process'
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { parse } from 'smol-toml'
import { afterAll, describe, expect, it } from 'vitest'

const at = (path: string) => fileURLToPath(new URL(path, import.meta.url))
const temp = mkdtempSync(join(tmpdir(), 'openspot-wrangler-'))
let count = 0
afterAll(() => rmSync(temp, { recursive: true, force: true }))

/** A server whose folder holds the `spots`, each the lines of its `[on]` and its program. */
function team(spots: Record<string, [on: string, program: string]>, { server = '', wrangler }: { server?: string; wrangler?: string } = {}) {
  const folder = join(temp, `${count++}`, 'Team Spots')
  for (const [id, [on, program]] of Object.entries(spots)) {
    mkdirSync(join(folder, 'spots', `${id}.spot`), { recursive: true })
    writeFileSync(join(folder, 'spots', `${id}.spot`, 'spot.toml'), `main = "main.js"\ntitle = "One"\n${on}`)
    writeFileSync(join(folder, 'spots', `${id}.spot`, 'main.js'), program)
  }
  writeFileSync(join(folder, 'server.toml'), server)
  if (wrangler !== undefined) writeFileSync(join(folder, 'wrangler.toml'), wrangler)
  const run = (word: string) => {
    const { status, stdout, stderr } = spawnSync(process.execPath, [at('../../src/command.ts'), word], { cwd: folder, encoding: 'utf8' })
    return { status, said: stdout + stderr }
  }
  return { folder, run, text: () => readFileSync(join(folder, 'wrangler.toml'), 'utf8') }
}

const plain: [string, string] = ['', 'export default { show: () => [] }']
const jobs: [string, string] = ['', 'export default {\n  jobs: {\n    async pay() {} },\n}']
const nightly: [string, string] = ['[on]\nschedule = ["0 2 * * *"]\n', 'export default { schedule() {} }']
const hook: [string, string] = ['[on]\nwebhook = true\n', 'export default { webhook() {} }']

describe('openspot-server wrangler', () => {
  it('writes the file of a new server, named after its folder, with only what its spots need', () => {
    const { run, text, folder } = team({ one: plain })
    expect(run('wrangler')).toEqual({ status: 0, said: 'Wrote wrangler.toml.\n' })
    expect(parse(text())).toEqual({
      name: 'team-spots', main: '.temp/index.ts', compatibility_date: '2026-06-01', build: { command: 'npx openspot-server build' },
      durable_objects: { bindings: [{ name: 'ACCOUNTS', class_name: 'KnownAccount' }] }, migrations: [{ tag: 'v1', new_sqlite_classes: ['KnownAccount'] }],
    })
    expect(run('build').status).toBe(0)
    expect(existsSync(join(folder, '.temp/index.ts'))).toBe(true)
  })

  it('adds jobs, runs and their clock to a file that is live, after its own migrations, and keeps each of its lines', () => {
    const live = '# ours\nname = "live"   # the name\nmain = ".temp/index.ts"\n\n[[durable_objects.bindings]]\nname = "ACCOUNTS"\nclass_name = "KnownAccount"\n\n[[migrations]]\ntag = "v1"\nnew_sqlite_classes = ["Old", "JobRecords"]\n\n[[migrations]]\ntag = "v3"\ndeleted_classes = ["Old", "JobRecords"]\nnew_sqlite_classes = ["KnownAccount"]\n'
    const { run, text } = team({ jobs, nightly, hook }, { wrangler: live })
    const failed = run('build')
    expect(failed.status).toBe(1)
    expect(failed.said).toContain('wrangler.toml lacks JOB_RECORDS, RUNS, the migration of JobRecords, AutomaticRuns, JOBS, a cron trigger. To add what it needs, run:\n\n  npx openspot-server wrangler\n')
    expect(run('wrangler').said).toBe('Added to wrangler.toml: JOB_RECORDS, RUNS, the migration of JobRecords, AutomaticRuns, JOBS, a cron trigger.\n')
    expect(text().startsWith(live)).toBe(true)
    const { migrations, workflows, triggers } = parse(text())
    expect((migrations as unknown[]).at(-1)).toEqual({ tag: 'v4', new_sqlite_classes: ['JobRecords', 'AutomaticRuns'] })
    expect([workflows, triggers]).toEqual([[{ name: 'live-jobs', binding: 'JOBS', class_name: 'Job' }], { crons: ['*/5 * * * *'] }])
    const before = text()
    expect(run('wrangler')).toEqual({ status: 0, said: 'wrangler.toml has all that the command can add.\n' })
    expect([text(), run('build').status]).toEqual([before, 0])
  })

  it('needs no cron for a webhook, and takes one that is there for a schedule', () => {
    const [webhook, own] = [team({ hook }), team({ nightly }, { wrangler: 'name = "own"\n[triggers]\ncrons = ["0 * * * *"]\n' })]
    expect([webhook.run('wrangler').status, own.run('wrangler').status]).toEqual([0, 0])
    expect(parse(webhook.text()).triggers).toBeUndefined()
    expect(parse(own.text()).triggers).toEqual({ crons: ['0 * * * *'] })
  })

  it('adds the flag of a database, and says how to make its Hyperdrive', () => {
    for (const [flags, expected] of [['', ['nodejs_compat']], ['compatibility_flags = []\n', ['nodejs_compat']], ['compatibility_flags = [\n  "one",\n]\n', ['nodejs_compat', 'one']]] as const) {
      const { run, text } = team({ one: plain }, { server: '[databases]\nshop = { env = "SHOP" }\n', wrangler: `name = "shop"\n${flags}compatibility_date = "2026-06-01"\n` })
      const { status, said } = run('wrangler')
      expect([status, parse(text()).compatibility_flags]).toEqual([1, expected])
      expect(said).toContain('npx wrangler hyperdrive create shop --caching-disabled')
      expect(run('build').said).toContain('lacks the Hyperdrive SHOP')
    }
  })

  it('leaves a file that its lines do not fit in, and gives them', () => {
    const inline = 'name = "a"\ndurable_objects = { bindings = [] }\n'
    const { run, text } = team({ one: plain }, { wrangler: inline })
    const { status, said } = run('wrangler')
    expect([status, text()]).toEqual([1, inline])
    expect(said).toContain('Add them yourself:\n\n[[durable_objects.bindings]]\nname = "ACCOUNTS"')
  })

  it('writes what wrangler takes', () => {
    const { run, folder } = team({ jobs, nightly })
    expect(run('wrangler').status).toBe(0)
    const text = readFileSync(join(folder, 'wrangler.toml'), 'utf8').replace('npx openspot-server build', `${process.execPath} ${at('../../src/command.ts')} build`)
    writeFileSync(join(folder, 'wrangler.toml'), text)
    const { status, stdout, stderr } = spawnSync(at('../../node_modules/.bin/wrangler'), ['deploy', '--dry-run', '--outdir', 'out'], { cwd: folder, encoding: 'utf8', env: { ...process.env, WRANGLER_SEND_METRICS: 'false' } })
    expect(stdout + stderr).toMatch(/env\.JOB_RECORDS \(JobRecords\)[\s\S]*env\.RUNS \(AutomaticRuns\)[\s\S]*env\.JOBS/)
    expect(status).toBe(0)
  }, 60_000)
})
