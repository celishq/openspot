/** What the browser keeps; nothing where a person forbids it. */
export const kept = {
  read(name: string): string | null {
    try {
      return localStorage.getItem(name)
    } catch {
      return null
    }
  },
  /** Keeps `text` under `name`, or nothing; whether the browser did. */
  write(name: string, text: string | undefined): boolean {
    try {
      if (text === undefined) localStorage.removeItem(name)
      else localStorage.setItem(name, text)
      return true
    } catch {
      return false
    }
  },
}
