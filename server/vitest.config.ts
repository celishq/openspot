import { cloudflareTest } from '@cloudflare/vitest-plugin'
import { defineConfig } from 'vitest/config'

const OBJECTS = ['test/objects/known-account.test.ts', 'test/objects/job-records.test.ts', 'test/objects/automatic-runs.test.ts']

/** A project whose tests run in the Workers runtime, with the worker and the bindings of `folder`. */
const workers = (name: string, folder: string, include: string[]) => ({
  plugins: [cloudflareTest({ main: `${folder}/worker.ts`, wrangler: { configPath: `${folder}/wrangler.toml` } })],
  test: { name, include },
})

export default defineConfig({
  test: {
    projects: [
      { test: { name: 'node', include: ['test/*.test.ts', 'test/{access,build,databases,frame,nostr,page,spots}/**/*.test.ts', 'test/automatic/cron-line.test.ts'] } },
      { test: { name: 'automatic', include: ['test/automatic/{schedule,webhook,run-sheets}.test.ts'], testTimeout: 30_000, hookTimeout: 30_000 } },
      { test: { name: 'jobs', include: ['test/jobs/*.test.ts'], testTimeout: 30_000, hookTimeout: 30_000 } },
      { test: { name: 'self-hosted', include: ['test/self-hosted/*.test.ts'], testTimeout: 30_000, hookTimeout: 30_000 } },
      { test: { name: 'files', include: ['test/files/*.test.ts'], testTimeout: 30_000, hookTimeout: 30_000 } },
      workers('objects', './test/objects', OBJECTS),
      workers('channels', './test/channels', ['test/channels/*.test.ts']),
    ],
  },
})
