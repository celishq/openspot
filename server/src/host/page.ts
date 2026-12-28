import { CSS, HTML, JS } from '../web/assets.ts'

/** What the page may load and reach: its own files and this server, and pictures of a spot over https. No other page may frame it. */
const POLICY = "default-src 'none'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' https: data:; connect-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'"

const FILES: Record<string, [type: string, body: string]> = {
  '/': ['text/html', HTML],
  '/page.css': ['text/css', CSS],
  '/page.js': ['text/javascript', JS],
}

/** The file of the page at `path`, if there is one. */
export function pageAt(path: string): Response | undefined {
  if (!Object.hasOwn(FILES, path)) return undefined
  const [type, body] = FILES[path]
  return new Response(body, {
    headers: { 'content-type': `${type}; charset=utf-8`, 'cache-control': 'no-cache', 'content-security-policy': POLICY, 'referrer-policy': 'no-referrer', 'x-content-type-options': 'nosniff' },
  })
}
