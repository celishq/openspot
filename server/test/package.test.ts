import { existsSync, readdirSync, readFileSync } from 'node:fs'
import { dirname, join, relative, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { expect, it } from 'vitest'

const root = fileURLToPath(new URL('..', import.meta.url))
const files = ['src', 'test'].flatMap((folder) => readdirSync(join(root, folder), { recursive: true }).map((file) => join(folder, String(file)))).filter((file) => file.endsWith('.ts'))
const { dependencies, devDependencies, peerDependencies } = JSON.parse(readFileSync(join(root, 'package.json'), 'utf8'))

/** The modules that `file` imports and may not: one outside this folder or not there, less `.temp/`, which a run makes, or a package that isn't one of `packages`. */
function strangers(file: string, packages: string[]): string[] {
  const names = [...readFileSync(join(root, file), 'utf8').matchAll(/(?:\bfrom|\bimport|\bimport\(|(new URL\()) ?'([\w@./:-]+)'/g)].map(([, path, name]) => (path && !name.includes(':') ? `./${name}` : name))
  return names.filter((name) => {
    if (name.startsWith('.')) {
      const path = resolve(root, dirname(file), name)
      const inside = relative(root, path)
      return inside.startsWith('..') || (inside !== '.temp' && !existsSync(path))
    }
    return !/^(node|cloudflare|https?):/.test(name) && !packages.some((each) => name === each || name.startsWith(`${each}/`))
  }).map((name) => `${file}: ${name}`)
}

it('takes nothing from the rest of the repo, so it can move to one of its own', () => {
  const all = Object.keys({ ...dependencies, ...devDependencies })
  const outside = files.flatMap((file) => strangers(file, file.startsWith('src/') ? Object.keys({ ...dependencies, ...peerDependencies }) : all))
  expect(files.length).toBeGreaterThan(40)
  expect(outside).toEqual([])
})

it('is private, and carries its license and the one of each package whose code it holds', () => {
  const read = (path: string) => readFileSync(join(root, path), 'utf8')
  const { private: isPrivate, files: shipped } = JSON.parse(read('package.json'))
  const notices = read('NOTICES.md')
  expect(isPrivate).toBe(true)
  expect(shipped).toContain('NOTICES.md')
  expect(read('LICENSE')).toMatch(/^MIT License/)
  for (const name of [...Object.keys(dependencies), 'lucide-static']) expect(notices, name).toContain(read(`node_modules/${name}/LICENSE`).trim())
})
