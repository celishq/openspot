import type { AddedFile, FileState } from '../../frame/added-file.ts'
import { messageOf } from '../message.ts'
import type { FileLink } from '../remote-spots.ts'

/** The way a file goes to its link; `hears` gets how much of it went, and says whether to go on. */
export type Way = (link: FileLink, file: File, hears: (sent: number) => boolean) => Promise<void>

/** The files that a person added to a form, by its fields. Each goes to its link at once. */
export class AddedFiles {
  private readonly fields = new Map<string, (AddedFile & { file: File })[]>()
  private readonly link: (field: string, file: File) => Promise<FileLink>
  private readonly draw: () => void
  private readonly isWanted: () => boolean
  private readonly way: Way
  private count = 0
  /** Those who wait until no file is on its way. */
  private waiting: (() => void)[] = []

  /** `link` asks where a file of a field goes, `draw` shows a change, and `isWanted` says whether the form is still there; each file goes by `way`. */
  constructor(link: (field: string, file: File) => Promise<FileLink>, draw: () => void, isWanted: () => boolean, way: Way) {
    this.link = link
    this.draw = draw
    this.isWanted = isWanted
    this.way = way
  }

  /** The files of each field, as their rows show them. */
  get shown(): Record<string, AddedFile[]> {
    return Object.fromEntries(this.fields)
  }

  /** The text of each file that was sent, by its field, as the action takes them. */
  get inputs(): Record<string, string[]> {
    return Object.fromEntries([...this.fields].map(([field, files]) => [field, files.flatMap(({ state }) => (state.is === 'sent' ? [state.text] : []))]))
  }

  /** The files that are on their way. */
  get coming(): AddedFile[] {
    return this.all.filter(({ state }) => state.is === 'coming')
  }

  /** The first file that was not sent. */
  get failed(): AddedFile | undefined {
    return this.all.find(({ state }) => state.is === 'failed')
  }

  has(field: string): boolean {
    return Boolean(this.fields.get(field)?.length)
  }

  /** Adds `files` to `field`, after those it has when it `isMany`, or in their place. */
  add(field: string, files: File[], isMany: boolean): void {
    const added = (isMany ? files : files.slice(0, 1)).map((file) => ({ id: ++this.count, name: file.name, size: file.size, state: { is: 'coming', sent: 0 } as FileState, file }))
    if (!added.length) return
    this.fields.set(field, [...(isMany ? this.fields.get(field) ?? [] : []), ...added])
    for (const { id } of added) this.send(id)
  }

  /** Sends the file `id`, again when it failed. */
  send(id: number): void {
    const found = this.find(id)
    if (!found) return
    const [field, one] = found
    this.move(one, { is: 'coming', sent: 0 })
    void this.sent(field, one)
  }

  remove(id: number): void {
    const [field] = this.find(id) ?? []
    if (field === undefined) return
    this.fields.set(field, (this.fields.get(field) ?? []).filter((one) => one.id !== id))
    this.changed()
  }

  /** Waits until no file is on its way. */
  async settled(): Promise<void> {
    if (this.coming.length) await new Promise<void>((resolve) => this.waiting.push(resolve))
  }

  private async sent(field: string, one: AddedFile & { file: File }): Promise<void> {
    try {
      const link = await this.link(field, one.file)
      await this.way(link, one.file, (sent) => {
        this.move(one, { is: 'coming', sent: Math.min(sent, 1) })
        return this.isWanted() && this.find(one.id) !== undefined
      })
      this.move(one, { is: 'sent', text: link.file })
    } catch (error) {
      this.move(one, { is: 'failed', why: messageOf(error) })
    }
  }

  private move(one: AddedFile, state: FileState): void {
    one.state = state
    this.changed()
  }

  /** Draws what changed, and lets go those who wait once nothing is on its way. */
  private changed(): void {
    this.draw()
    if (!this.coming.length) for (const goes of this.waiting.splice(0)) goes()
  }

  private get all() {
    return [...this.fields.values()].flat()
  }

  private find(id: number) {
    for (const [field, files] of this.fields) {
      const one = files.find((each) => each.id === id)
      if (one) return [field, one] as const
    }
    return undefined
  }
}
