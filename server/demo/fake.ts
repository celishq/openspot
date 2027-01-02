import { errorOf, fieldsOf, frameOf } from '../src/frame/lines.ts'
import { MEMBER } from '../src/access/member-header.ts'
import { FRAME, FRAME_STEPS, STATES, type Step } from './states.ts'
import { keyOf } from '../src/page/sign-in/session.ts'
import { TEAM } from './team.ts'

const search = new URLSearchParams(location.search)

/** How long the made-up server takes, in milliseconds, and how long a step may wait for what it presses. */
const TAKES = search.get('server') === 'slow' ? 1500 : 60
const PATIENCE = 5000

/** The least time that a message waits before it leaves; one that a step brings up stays. */
const LEAVES = 4000

const name = search.get('state') ?? 'sign-in'
const isFrame = name.startsWith(FRAME)
localStorage.setItem(`openspot.wallpaper.${keyOf(new Uint8Array(32).fill(7)).pubkey}`, search.get('wall') ?? '')
const real = window.fetch.bind(window)
const later = window.setTimeout.bind(window)
const pause = (ms: number) => new Promise<void>((resolve) => later(resolve, ms))

const secret = new Uint8Array(32).fill(7).buffer
const credential = { rawId: secret, getClientExtensionResults: () => ({ prf: { enabled: true, results: { first: secret } } }) }
Object.defineProperty(navigator, 'credentials', { value: { get: async () => credential, create: async () => credential } })

function listed(): string {
  if (name === 'waiting' || name === 'no-role') return ''
  const team = Object.entries(TEAM).map(([item, { title, icon, detail, sizes, toml }]) => ({ item, title, icon, detail, 'data.sizes': sizes, 'data.searched': toml?.includes('search = true') || undefined }))
  return frameOf(isFrame ? [{ item: 'sample', title: name.slice(FRAME.length), icon: 'rectangle' }, ...team] : team)
}

function answered(id: string, body: string): string {
  const fields = fieldsOf(body)
  const inputs = Object.fromEntries(fields.filter(({ key }) => key.startsWith('input.')).map(({ key, value }) => [key.slice('input.'.length), value]))
  const word = fields.find(({ key }) => key === 'arg')?.value ?? 'show'
  const { card } = TEAM[id]
  if (card && inputs['openspot.event'] === 'openspot.panel.open') return frameOf(card)
  const answer = TEAM[id].answer({ word, route: inputs['openspot.route'] ?? '', inputs })
  return answer instanceof Error ? errorOf(answer) : frameOf(answer)
}

/** Answers the page as the server of a made-up team, and lets every other request through. */
window.fetch = async (input, init) => {
  const { pathname } = new URL(String(input), location.href)
  if (!pathname.startsWith('/spots')) return real(input, init)
  await pause(TAKES)
  const [, , id, file] = pathname.split('/')
  const isKnown = new Headers(init?.headers).has('authorization')
  if (!id) return new Response(isKnown ? listed() : '', { headers: isKnown && name !== 'waiting' && name !== 'stranger' ? { [MEMBER]: 'maria-silva' } : {} })
  if (name === 'loading') return new Promise(() => {})
  if (id === 'sample') return file ? new Response('title = "Sample"\n') : real(`/frame/${encodeURIComponent(name.slice(FRAME.length))}`)
  const { title, toml = '' } = TEAM[id]
  return new Response(file ? `title = ${JSON.stringify(title)}\n${toml}` : answered(id, String(init?.body)))
}

async function found({ does, at }: Step): Promise<HTMLElement> {
  for (const end = Date.now() + PATIENCE; Date.now() < end; await pause(15)) {
    const element = document.querySelector<HTMLElement>(at)
    if (element && (does === 'see' || !element.matches(':disabled'))) return element
  }
  throw new Error(`The state ${name} never showed ${at}.`)
}

async function take(step: Step): Promise<void> {
  const element = await found(step)
  if (step.does === 'click') element.click()
  if (step.does === 'actions') {
    const { right, bottom } = element.getBoundingClientRect()
    element.dispatchEvent(new MouseEvent('contextmenu', { bubbles: true, cancelable: true, clientX: right - 180, clientY: bottom - 12 }))
  }
  if (step.does === 'key') element.dispatchEvent(new KeyboardEvent('keydown', { key: step.words, bubbles: true }))
  if (step.does === 'type') {
    ;(element as HTMLInputElement).value = step.words ?? ''
    element.dispatchEvent(new Event('input', { bubbles: true }))
  }
}

/** Leads the page to its state, then tells the stage. */
async function lead(): Promise<void> {
  window.setTimeout = ((run: () => void, ms?: number) => (Number(ms) >= LEAVES ? 0 : later(run, ms))) as typeof window.setTimeout
  try {
    for (const each of isFrame ? FRAME_STEPS : STATES[name].steps) await take(each)
    document.documentElement.dataset.demo = 'ready'
  } catch (error) {
    document.documentElement.dataset.demo = 'failed'
    console.error(error)
  }
  window.setTimeout = later as typeof window.setTimeout
}

void lead()
