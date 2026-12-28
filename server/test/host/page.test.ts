import { expect, it } from 'vitest'
import { server } from '../../src/host/server.ts'

const worker = server({ members: {}, roles: {}, settings: {} }, {})
const get = (path: string, method = 'GET') => worker.fetch(new Request(`http://localhost${path}`, { method }), {} as never)

it('serves the page and its files, which load nothing from elsewhere and which no page may frame', async () => {
  const html = await get('/')
  expect([html.status, html.headers.get('content-type')]).toEqual([200, 'text/html; charset=utf-8'])
  expect(html.headers.get('content-security-policy')).toMatch(/script-src 'self';.*connect-src 'self';.*frame-ancestors 'none'/)
  const files = [...(await html.text()).matchAll(/(?:src|href)="(\/[^"]+)"/g)].map(([, path]) => path)
  expect(files).toEqual(['/page.css', '/page.js'])
  for (const path of files) expect((await get(path)).status).toBe(200)
  expect([(await get('/', 'POST')).status, (await get('/page.map')).status]).toEqual([404, 404])
})
