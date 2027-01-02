import { CSS, HTML, JS, PHOTOS } from './assets.ts'

/** What the page may load and reach: its own files, this server and the `storages` that take files, and pictures of a spot over https. No other page may frame it. */
const policy = (storages: string[]) => `default-src 'none'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' https: data:; connect-src ${["'self'", ...storages].join(' ')}; base-uri 'none'; form-action 'none'; frame-ancestors 'none'`

/** A file of the page: what it holds, the tag that changes with it, and how a browser may use it. */
interface Asset {
  type: string
  tag: string
  body: () => string | Uint8Array<ArrayBuffer>
  headers: Record<string, string>
}

const TEXTS: Record<string, [type: string, file: { text: string; tag: string }]> = {
  '/': ['text/html', HTML],
  '/page.css': ['text/css', CSS],
  '/page.js': ['text/javascript', JS],
}

const PHOTO = '/wallpapers/'

/** A text of the page, which the browser asks for each time, and which may send files to `storages`. */
function textAt(path: string, storages: string[]): Asset | undefined {
  if (!Object.hasOwn(TEXTS, path)) return undefined
  const [type, { text, tag }] = TEXTS[path]
  return {
    type: `${type}; charset=utf-8`,
    tag: storages.length ? tag.replace(/"$/, `+${storages.join('+')}"`) : tag,
    body: () => text,
    headers: { 'cache-control': 'no-cache', 'content-security-policy': policy(storages), 'referrer-policy': 'no-referrer' },
  }
}

/** The photo of a wallpaper, which the browser may show for a day before it asks again. */
function photoAt(path: string): Asset | undefined {
  const name = path.slice(PHOTO.length)
  if (!path.startsWith(PHOTO) || !Object.hasOwn(PHOTOS, name)) return undefined
  const { base64, tag } = PHOTOS[name]
  return { type: 'image/webp', tag, body: () => Uint8Array.from(atob(base64), (each) => each.charCodeAt(0)), headers: { 'cache-control': 'public, max-age=86400' } }
}

/** The file of the page that `request` asks for, if there is one; one that the browser still has isn't sent again. The page may send files to `storages`. */
export function pageFor(request: Request, storages: string[] = []): Response | undefined {
  const path = new URL(request.url).pathname
  const asset = request.method === 'GET' ? (textAt(path, storages) ?? photoAt(path)) : undefined
  if (!asset) return undefined
  const { type, tag, body, headers } = asset
  const isKept = request.headers.get('if-none-match')?.split(',').some((each) => each.trim().replace(/^W\//, '') === tag)
  return new Response(isKept ? null : body(), { status: isKept ? 304 : 200, headers: { 'content-type': type, etag: tag, 'x-content-type-options': 'nosniff', ...headers } })
}
