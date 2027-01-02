import type { Inputs } from '../remote-spots.ts'

const FIELD = '[data-field]'

/** What a control matches that a person can use. */
export const USABLE = ':not(:disabled, [readonly])'

/** The controls inside `root` that a person fills in. */
export class Fields {
  private readonly root: HTMLElement

  constructor(root: HTMLElement) {
    this.root = root
  }

  /** What the field that `control` belongs to holds: a switch says true or false, and a list each value chosen. */
  valueOf(control: HTMLInputElement): string | string[] {
    const all = [...this.root.querySelectorAll<HTMLInputElement>(`[data-field="${CSS.escape(control.dataset.field ?? '')}"]`)]
    if (control.type === 'radio') return all.find((each) => each.checked)?.value ?? ''
    if (control.type === 'checkbox') return control.dataset.type?.startsWith('[') ? all.filter((each) => each.checked).map((each) => each.value) : String(control.checked)
    return control.value
  }

  /** What each field of `form` holds, by its name. */
  inputsOf(form: HTMLFormElement): Inputs {
    return Object.fromEntries([...form.querySelectorAll<HTMLInputElement>(FIELD)].map((field) => [field.dataset.field ?? '', this.valueOf(field)]))
  }

  /** The first field of `form` that is empty and may not be, or holds what it can't take. */
  lackingOf(form: HTMLFormElement): HTMLInputElement | undefined {
    return [...form.querySelectorAll<HTMLInputElement>(FIELD)].find((field) => !field.checkValidity())
  }

  /** Gives each control outside a form back what the frame says it holds, after a change that was refused. */
  restore(): void {
    for (const control of this.root.querySelectorAll<HTMLInputElement | HTMLSelectElement>(`.w-sheet ${FIELD}`)) {
      if (control.closest('form') || control === document.activeElement && control.matches('.w-text')) continue
      if (control instanceof HTMLSelectElement) control.value = control.querySelector<HTMLOptionElement>('option[selected]')?.value ?? ''
      else if (control.type === 'checkbox' || control.type === 'radio') control.checked = control.defaultChecked
      else control.value = control.defaultValue
    }
  }
}
