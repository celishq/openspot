import { existsSync, readdirSync, readFileSync, watch } from 'node:fs'
import { createServer, type ServerResponse } from 'node:http'
import { fileURLToPath } from 'node:url'
import { build } from 'esbuild'

/** Serves the demo of the page to this computer alone: a stage, the real page on a made-up team, and the looks to choose from. */
const PORT = Number(process.env.PORT ?? 8799)

/** How long the files stay still before the stage loads again, in milliseconds. */
const STILL = 100

const root = new URL('../', import.meta.url)
const images = new URL('../docs/images/', root)
const read = (path: string) => readFileSync(new URL(path, root), 'utf8')

async function script(path: string, format: 'esm' | 'iife' = 'esm'): Promise<string> {
  const { outputFiles } = await build({ entryPoints: [fileURLToPath(new URL(path, root))], bundle: true, format, target: 'es2022', write: false, logLevel: 'silent' })
  return outputFiles[0].text
}

/** The styles of the page as `theme` shows them, whatever the computer's own theme is. */
const styles = (theme: string, ...paths: string[]) =>
  paths.map(read).join('\n').replaceAll('(prefers-color-scheme: light)', theme === 'light' ? 'all' : 'not all').replace('color-scheme: dark light', `color-scheme: ${theme}`)

const STILL_BAR = '.w-wait { animation-play-state: paused; animation-delay: -1.5s; }'
const PAGE = ['src/frame/html/frame.css', 'src/page/page.css']

/** A picture of the app stands for a frame when both have its name. */
const pictured = () => readdirSync(images).filter((name) => name.endsWith('.frame') && existsSync(new URL(name.replace('.frame', '.png'), images))).map((name) => name.replace('.frame', ''))

const themed = (search: URLSearchParams) => (search.get('theme') === 'light' ? 'light' : 'dark')

const ROUTES: Record<string, (search: URLSearchParams) => string | Promise<string>> = {
  '/': () => read('demo/stage.html'),
  '/stage.js': () => script('demo/stage.ts'),
  '/fake.js': () => script('demo/fake.ts', 'iife'),
  '/page.js': () => script('src/page/browser/page.ts'),
  '/frames': () => JSON.stringify(pictured()),
  '/page': (search) => read('src/page/page.html').replace('<link rel="stylesheet" href="/page.css">', `<style>${styles(themed(search), ...PAGE)}${search.get('state') === 'undo' ? STILL_BAR : ''}</style>`).replace('<script type="module"', '<script src="/fake.js"></script>\n<script type="module"'),
  '/look': async (search) => {
    const code = await script('demo/looks.ts')
    const { lookOf } = (await import(`data:text/javascript;base64,${Buffer.from(code).toString('base64')}`)) as typeof import('./looks.ts')
    return `<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Look</title><style>${styles(themed(search), ...PAGE, 'demo/looks.css')}</style><body class="f-stage" inert>${lookOf(search.get('look') ?? 'a', search.get('state') ?? 'home')}</body></html>`
  },
}

const typeOf = (path: string) => (path.endsWith('.js') ? 'text/javascript' : path === '/frames' ? 'application/json' : 'text/html')

const stages = new Set<ServerResponse>()
let saved: ReturnType<typeof setTimeout> | undefined
for (const folder of ['src', 'demo']) {
  watch(new URL(folder, root), { recursive: true }, () => {
    clearTimeout(saved)
    saved = setTimeout(() => { for (const stage of stages) stage.write('data: saved\n\n') }, STILL)
  })
}

createServer(async (request, response) => {
  const { pathname, searchParams } = new URL(request.url ?? '/', 'http://localhost')
  if (pathname === '/saves') {
    response.writeHead(200, { 'content-type': 'text/event-stream', 'cache-control': 'no-cache' })
    stages.add(response)
    request.on('close', () => stages.delete(response))
    return
  }
  try {
    const [, kind, given = ''] = pathname.split('/')
    const name = pictured().find((each) => each === decodeURIComponent(given))
    if (name && kind === 'picture') return void response.writeHead(200, { 'content-type': 'image/png' }).end(readFileSync(new URL(`${name}.png`, images)))
    if (name && kind === 'frame') return void response.writeHead(200, { 'content-type': 'text/plain; charset=utf-8' }).end(readFileSync(new URL(`${name}.frame`, images)))
    if (!Object.hasOwn(ROUTES, pathname)) return void response.writeHead(404).end()
    response.writeHead(200, { 'content-type': `${typeOf(pathname)}; charset=utf-8`, 'cache-control': 'no-store' }).end(await ROUTES[pathname](searchParams))
  } catch (error) {
    console.error(error)
    if (!response.headersSent) response.writeHead(500, { 'content-type': 'text/plain; charset=utf-8' })
    response.end(String(error))
  }
}).listen(PORT, 'localhost', () => console.info(`The demo is at http://localhost:${PORT}`))
