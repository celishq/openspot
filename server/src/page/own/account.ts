import { frameOf } from '../../frame/lines.ts'
import type { RemoteSpot } from '../remote-spot.ts'
import { lineOf } from '../sign-in/door.ts'
import { OWN_SIZES, type OwnSpot } from './own-spot.ts'

/** Who uses the page: the key that their passkey makes, the name they joined with, and the one that the server knows them by. */
export interface Person {
  npub?: string
  name: string
  member?: string
}

/** What the account spot does on the page. */
export interface AccountActs {
  signIn: () => void
  signOut: () => void
  copy: (text: string) => void
}

/** A paragraph of a sheet, in a box, since a text of the sheet itself is a row of one line. */
const said = (words: string) => [{ box: 'openspot-about' }, { text: 'says', parent: 'openspot-about', value: words, class: 'text-secondary line-clamp-4' }]

/** The spot that says who the server takes a person for, and which key their passkey makes. */
export class Account implements OwnSpot {
  readonly toml = 'title = "Account"\nicon = "person.crop.circle"\n[actions.copy]\n[actions.sign-out]\n'
  private readonly person: () => Person
  private readonly acts: AccountActs

  constructor(person: () => Person, acts: AccountActs) {
    this.person = person
    this.acts = acts
  }

  get spot(): RemoteSpot {
    return { id: 'openspot.account', title: this.isSignedIn ? 'Account' : 'Sign In', detail: this.detail, icon: 'person.crop.circle', sizes: OWN_SIZES, isSearched: false, keywords: ['account', 'key', 'log in', 'log out', 'passkey', 'sign in', 'sign out'] }
  }

  /** Whether the server knows them: by their passkey, or since something before it signs for them. */
  private get isSignedIn(): boolean {
    const { npub, member } = this.person()
    return npub !== undefined || member !== undefined
  }

  private get detail(): string {
    const { member } = this.person()
    if (!this.isSignedIn) return 'Use the spots of your team'
    return member === undefined ? 'Not a member yet' : `Signed in as ${member}`
  }

  press(): boolean {
    if (this.isSignedIn) return false
    this.acts.signIn()
    return true
  }

  async answer(word: string): Promise<string> {
    const { npub, name, member } = this.person()
    const { title: called } = this.spot
    if (npub === undefined) return word === 'show' ? frameOf([{ frame: '', title: called, detail: this.detail }, ...said('This server signs in for you, so there is no key here.')]) : ''
    const line = member === undefined ? lineOf({ name, npub }) : npub
    if (word === 'copy') this.acts.copy(line)
    if (word === 'sign-out') this.acts.signOut()
    if (word !== 'show') return ''
    const [title, says, copy] = member === undefined
      ? ['Your line', "This server doesn't know your key yet, so you see only what is open to anyone. Send this line to the person who runs it.", 'Copy Line']
      : ['Your key', 'The key is public, so you can share it. It must be the one beside your name in server.toml.', 'Copy Key']
    return frameOf([
      { frame: '', title: called, detail: this.detail },
      ...said(says),
      { field: 'key', title, type: 'text', variant: 'multiline', value: line, readonly: true },
      { button: 'copy', title: copy, pin: 'bottom' },
      { button: 'sign-out', title: 'Sign Out', pin: 'bottom' },
    ])
  }
}
