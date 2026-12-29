import { CSS, HTML, JS } from './assets.ts'

/** What the page may load and reach: its own files and this server, and pictures of a spot over https. No other page may frame it. */
const POLICY = "default-src 'none'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' https: data:; connect-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'"

const FILES: Record<string, [type: string, file: { text: string; tag: string }]> = {
  '/': ['text/html', HTML],
  '/page.css': ['text/css', CSS],
  '/page.js': ['text/javascript', JS],
}

/** The file of the page that `request` asks for, if there is one; one that the browser still has isn't sent again. */
export function pageFor(request: Request): Response | undefined {
  const path = new URL(request.url).pathname
  if (request.method !== 'GET' || !Object.hasOwn(FILES, path)) return undefined
  const [type, { text, tag }] = FILES[path]
  const isKept = request.headers.get('if-none-match')?.split(',').some((each) => each.trim().replace(/^W\//, '') === tag)
  return new Response(isKept ? null : text, {
    status: isKept ? 304 : 200,
    headers: { 'content-type': `${type}; charset=utf-8`, 'cache-control': 'no-cache', etag: tag, 'content-security-policy': POLICY, 'referrer-policy': 'no-referrer', 'x-content-type-options': 'nosniff' },
  })
}
