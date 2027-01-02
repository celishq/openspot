import { CSS, HTML, JS, PHOTOS } from './assets.ts'

/** What the page may load and reach: its own files, this server and the `storages` that take files, and pictures of a spot over https. No other page may frame it. */
const policy = (storages: string[]) => `default-src 'none'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' https: data:; connect-src ${["'self'", ...storages].join(' ')}; base-uri 'none'; form-action 'none'; frame-ancestors 'none'`

const FILES: Record<string, [type: string, file: { text: string; tag: string }]> = {
  '/': ['text/html', HTML],
  '/page.css': ['text/css', CSS],
  '/page.js': ['text/javascript', JS],
}

const PHOTO = '/wallpapers/'

/** Whether the browser of `request` still has the file with `tag`. */
const isKept = (request: Request, tag: string) => request.headers.get('if-none-match')?.split(',').some((each) => each.trim().replace(/^W\//, '') === tag) === true

/** The photo of a wallpaper, which the browser may show for a day before it asks again. */
function photoFor(request: Request, name: string): Response | undefined {
  if (!Object.hasOwn(PHOTOS, name)) return undefined
  const { base64, tag } = PHOTOS[name]
  const has = isKept(request, tag)
  return new Response(has ? null : Uint8Array.from(atob(base64), (each) => each.charCodeAt(0)), {
    status: has ? 304 : 200,
    headers: { 'content-type': 'image/webp', 'cache-control': 'public, max-age=86400', etag: tag, 'x-content-type-options': 'nosniff' },
  })
}

/** The file of the page that `request` asks for, if there is one; one that the browser still has isn't sent again. The page may send files to `storages`. */
export function pageFor(request: Request, storages: string[] = []): Response | undefined {
  const path = new URL(request.url).pathname
  if (request.method !== 'GET') return undefined
  if (path.startsWith(PHOTO)) return photoFor(request, path.slice(PHOTO.length))
  if (!Object.hasOwn(FILES, path)) return undefined
  const [type, { text, tag: own }] = FILES[path]
  const tag = storages.length ? own.replace(/"$/, `+${storages.join('+')}"`) : own
  const has = isKept(request, tag)
  return new Response(has ? null : text, {
    status: has ? 304 : 200,
    headers: { 'content-type': `${type}; charset=utf-8`, 'cache-control': 'no-cache', etag: tag, 'content-security-policy': policy(storages), 'referrer-policy': 'no-referrer', 'x-content-type-options': 'nosniff' },
  })
}
