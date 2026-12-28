import { cloudflareTest } from '@cloudflare/vitest-plugin'
import { defineConfig } from 'vitest/config'

const ACCOUNTS = 'test/host/known-account.test.ts'

/** A project whose tests run in the Workers runtime, with the worker and the bindings of `folder`. */
const workers = (name: string, folder: string, include: string[]) => ({
  plugins: [cloudflareTest({ main: `${folder}/worker.ts`, wrangler: { configPath: `${folder}/wrangler.toml` } })],
  test: { name, include },
})

export default defineConfig({
  test: {
    projects: [
      { test: { name: 'node', include: ['test/*.test.ts', 'test/{host,nostr,web}/**/*.test.ts'], exclude: [ACCOUNTS] } },
      workers('accounts', './test/host', [ACCOUNTS]),
      workers('channels', './test/channels', ['test/channels/*.test.ts']),
    ],
  },
})
