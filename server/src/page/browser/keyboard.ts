/** What the keys of the page do: ⌘↩ or Ctrl ↩ confirms, Escape leaves, and the arrows step through the rows. */
export class Keyboard {
  private readonly root: HTMLElement
  private readonly confirm: () => void
  private readonly leave: () => void

  constructor(root: HTMLElement, { confirm, leave }: { confirm: () => void; leave: () => void }) {
    this.root = root
    this.confirm = confirm
    this.leave = leave
  }

  listen(): void {
    addEventListener('keydown', (event) => {
      if (event.key === 'Enter' && (event.metaKey || event.ctrlKey)) this.confirm()
      else if (event.key === 'Escape') this.leave()
      else if (event.key === 'ArrowDown' || event.key === 'ArrowUp') this.step(event)
    })
  }

  private step(event: KeyboardEvent): void {
    const active = document.activeElement
    if (!active?.matches('.w-press, .w-menu button, .w-search')) return
    const all = [...this.root.querySelectorAll<HTMLElement>(active.closest('.w-menu') ? '.w-menu button' : active.closest('.w-list') ? '.w-list .w-press' : '.w-open .w-press')]
    const next = all[all.indexOf(active as HTMLElement) + (event.key === 'ArrowDown' ? 1 : -1)]
    if (!next) return
    event.preventDefault()
    next.focus()
  }
}
