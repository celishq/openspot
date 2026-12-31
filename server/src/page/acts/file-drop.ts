const OVER = 'w-dropping'

/** The files that a person chooses for a field, or drops on its form, which `adds` gets. */
export class FileDrop {
  private readonly root: HTMLElement
  private readonly adds: (field: string, files: File[]) => void

  constructor(root: HTMLElement, adds: (field: string, files: File[]) => void) {
    this.root = root
    this.adds = adds
  }

  listen(): void {
    this.root.addEventListener('change', ({ target }) => {
      if (!(target instanceof HTMLInputElement) || target.dataset.file === undefined) return
      const files = [...(target.files ?? [])]
      target.value = ''
      this.adds(target.dataset.file, files)
    })
    this.root.addEventListener('dragover', (event) => {
      if (!event.dataTransfer?.types.includes('Files')) return
      event.preventDefault()
      const field = this.fieldAt(event)
      event.dataTransfer.dropEffect = field ? 'copy' : 'none'
      this.mark(field)
    })
    this.root.addEventListener('dragleave', ({ relatedTarget }) => {
      if (!relatedTarget) this.mark()
    })
    this.root.addEventListener('drop', (event) => {
      if (!event.dataTransfer?.types.includes('Files')) return
      event.preventDefault()
      const field = this.fieldAt(event)
      this.mark()
      if (field) this.adds(field.dataset.drop ?? '', [...event.dataTransfer.files])
    })
  }

  /** The field under the pointer that takes files, or else the first one of the form there. */
  private fieldAt({ target }: DragEvent): HTMLElement | null {
    if (!(target instanceof Element)) return null
    return target.closest<HTMLElement>('[data-drop]') ?? target.closest('.w-sheet')?.querySelector<HTMLElement>('[data-drop]') ?? null
  }

  private mark(field?: HTMLElement | null): void {
    for (const each of this.root.querySelectorAll(`.${OVER}`)) if (each !== field) each.classList.remove(OVER)
    field?.classList.add(OVER)
  }
}
