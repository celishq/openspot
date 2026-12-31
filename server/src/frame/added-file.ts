/** Where a file that a person added to a form is: on its way with how much of it went, from 0 to 1, sent with the text that the action takes for it, or failed with why. */
export type FileState = { is: 'coming'; sent: number } | { is: 'sent'; text: string } | { is: 'failed'; why: string }

/** A file that a person added to a form. */
export interface AddedFile {
  id: number
  name: string
  size: number
  state: FileState
}
