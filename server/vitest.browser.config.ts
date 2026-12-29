import { defineConfig } from 'vitest/config'

/** Two files at a time: each opens its own browsers, and more of them starve one another of frames on a small machine. */
export default defineConfig({ test: { include: ['test/browser/*.test.ts'], testTimeout: 30_000, hookTimeout: 30_000, maxWorkers: 2 } })
