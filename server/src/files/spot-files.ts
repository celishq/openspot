import type { Bucket, Kept } from './bucket.ts'
import { type SentFile, Upload, UPLOADS } from './upload.ts'

/** How long a link to a file works when a spot doesn't say, in seconds. */
const LINK = 300

/** The `env.files.<name>` of a spot: the files that it keeps in a bucket, each by its path, such as `orders/42/receipt.pdf`. */
export type Files = {
  /** Keeps a file that a person sent, or a text, as `path`, in place of what was there, and gives the path. */
  keep: (file: SentFile | string, path: string, more?: { type?: string }) => Promise<string>
  /** Up to 1,000 files whose path starts with `folder`, by their paths; `after` gives those after a path. */
  list: (folder?: string, more?: { after?: string }) => Promise<Kept[]>
  /** The answer that holds a file, to read as `text()`, `json()` or `arrayBuffer()`. */
  read: (file: SentFile | string) => Promise<Response>
  /** A link that downloads the file as `name` for anyone who has it, for 5 minutes or `seconds`. */
  link: (path: string, more?: { name?: string; seconds?: number }) => Promise<string>
  /** Deletes the file, if there is one. */
  delete: (path: string) => Promise<void>
}

/** The files that `spot` keeps in `bucket`, which its program calls `env.files.<name>`. */
export function filesOf(name: string, spot: string, bucket: () => Bucket): Files {
  const own = (path: unknown, isFolder = false): string => {
    if (typeof path !== 'string' || (!path && !isFolder)) throw new Error(`env.files.${name} takes a path, such as orders/42/receipt.pdf.`)
    if (path.startsWith(UPLOADS) || path.startsWith('/') || path.split('/').some((part) => part === '.' || part === '..')) throw new Error(`env.files.${name} takes no path such as ${path}.`)
    return path
  }
  const uploaded = ({ upload }: SentFile) => {
    if (!/^[0-9a-f-]{36}$/.test(String(upload))) throw new Error(`env.files.${name} takes a file that a person sent, as the action got it.`)
    return Upload.path(spot, upload)
  }
  return {
    keep: async (file, path, { type = 'text/plain; charset=utf-8' } = {}) => {
      const to = own(path)
      if (typeof file === 'string') await bucket().write(to, file, type)
      else if (!(await bucket().copy(uploaded(file), to))) throw new Error(`${file.name} isn't there any more. Keep a file within a day.`)
      return to
    },
    list: async (folder = '', { after } = {}) => (await bucket().list(own(folder, true), after)).filter(({ path }) => !path.startsWith(UPLOADS)),
    read: async (file) => bucket().read(typeof file === 'string' ? own(file) : uploaded(file)),
    link: async (path, { name: saved = path.split('/').pop() ?? '', seconds = LINK } = {}) => {
      const as = encodeURIComponent(saved).replace(/['()*]/g, (each) => `%${each.charCodeAt(0).toString(16)}`)
      return bucket().address.link('GET', own(path), { query: { 'response-content-disposition': `attachment; filename*=UTF-8''${as}` }, seconds })
    },
    delete: async (path) => bucket().delete(own(path)),
  }
}
