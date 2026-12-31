import type { AddedFile } from '../../frame/html/files.ts'
import { messageOf } from '../message.ts'
import type { FileLink } from '../remote-spots.ts'

/** The way a file goes to its link; `hears` gets how much of it went, and says whether to go on. */
export type Way = (link: FileLink, file: File, hears: (sent: number) => boolean) => Promise<void>

/** The files that a person added to a form, by its fields. Each goes to its link at once. */
export class AddedFiles {
  private readonly fields = new Map<string, (AddedFile & { file: File; work?: Promise<void> })[]>()
  private readonly link: (field: string, file: File) => Promise<FileLink>
  private readonly draw: () => void
  private readonly isWanted: () => boolean
  private readonly way: Way
  private count = 0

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
    return Object.fromEntries([...this.fields].map(([field, files]) => [field, files.flatMap(({ text }) => text ?? [])]))
  }

  /** The files that are on their way. */
  get coming(): AddedFile[] {
    return this.all.filter(({ text, error }) => text === undefined && error === undefined)
  }

  /** The first file that was not sent. */
  get failed(): AddedFile | undefined {
    return this.all.find(({ error }) => error !== undefined)
  }

  has(field: string): boolean {
    return Boolean(this.fields.get(field)?.length)
  }

  /** Adds `files` to `field`, after those it has when it `isMany`, or in their place. */
  add(field: string, files: File[], isMany: boolean): void {
    const added = (isMany ? files : files.slice(0, 1)).map((file) => ({ id: ++this.count, name: file.name, size: file.size, sent: 0, file }))
    if (!added.length) return
    this.fields.set(field, [...(isMany ? this.fields.get(field) ?? [] : []), ...added])
    for (const { id } of added) this.send(id)
  }

  /** Sends the file `id`, again when it failed. */
  send(id: number): void {
    const found = this.find(id)
    if (!found) return
    const [field, one] = found
    Object.assign(one, { sent: 0, error: undefined })
    one.work = this.sent(field, one)
    this.draw()
  }

  remove(id: number): void {
    const [field] = this.find(id) ?? []
    if (field === undefined) return
    this.fields.set(field, (this.fields.get(field) ?? []).filter((one) => one.id !== id))
    this.draw()
  }

  /** Waits until no file is on its way. */
  async settled(): Promise<void> {
    while (this.coming.length) await Promise.all(this.all.map(({ work }) => work))
  }

  private async sent(field: string, one: AddedFile & { file: File }): Promise<void> {
    try {
      const link = await this.link(field, one.file)
      await this.way(link, one.file, (sent) => {
        one.sent = Math.min(sent, 1)
        this.draw()
        return this.isWanted() && this.find(one.id) !== undefined
      })
      one.text = link.file
    } catch (error) {
      one.error = messageOf(error)
    }
    this.draw()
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
