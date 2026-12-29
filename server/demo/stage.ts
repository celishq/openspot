import { DRAWN, FRAME, LOOKS, STATES } from './states.ts'

const SWITCHES = {
  look: { now: 'Today', ...Object.fromEntries(Object.entries(LOOKS).map(([name, { title }]) => [name, title])) },
  theme: { dark: 'Dark', light: 'Light' },
  width: { wide: 'Wide', phone: 'Phone' },
}
type Switch = keyof typeof SWITCHES

const at = <E = HTMLElement>(selector: string) => document.querySelector(selector) as E
const [states, says, stage, page, picture] = [at<HTMLSelectElement>('#state'), at('#says'), at('main'), at<HTMLIFrameElement>('iframe'), at<HTMLImageElement>('img')]
const frames: string[] = await (await fetch('/frames')).json()
const chosen: Record<Switch | 'state', string> = { look: 'now', theme: 'dark', width: 'wide', state: 'home', ...Object.fromEntries(new URLSearchParams(location.hash.slice(1))) }

function options(): void {
  const isNow = chosen.look === 'now'
  const all = Object.entries(STATES).filter(([name]) => isNow || DRAWN.includes(name))
  if (!isNow && !DRAWN.includes(chosen.state)) chosen.state = 'home'
  const group = (label: string, of: [string, string][]) => `<optgroup label="${label}">${of.map(([name, title]) => `<option value="${name}"${name === chosen.state ? ' selected' : ''}>${title}</option>`).join('')}</optgroup>`
  states.innerHTML = group('States', all.map(([name, { title }]) => [name, title])) + (isNow ? group('Beside the app', frames.map((name) => [FRAME + name, name])) : '')
}

function show(): void {
  options()
  history.replaceState(null, '', `#${new URLSearchParams(chosen)}`)
  const { look, state, theme, width } = chosen
  for (const input of document.querySelectorAll<HTMLInputElement>('fieldset input')) input.checked = chosen[input.name as Switch] === input.value
  stage.dataset.width = width
  says.textContent = look === 'now' ? (state.startsWith(FRAME) ? "The page, beside the app's own picture." : 'The real page, with a made-up server. You can press everything.') : `${LOOKS[look].says} A still picture.`
  page.src = look === 'now' ? `/page?${new URLSearchParams({ state, theme })}` : `/look?${new URLSearchParams({ look, state, theme })}`
  picture.hidden = !state.startsWith(FRAME)
  if (!picture.hidden) picture.src = `/picture/${state.slice(FRAME.length)}`
}

for (const [name, titles] of Object.entries(SWITCHES)) {
  at(`#${name}`).innerHTML = Object.entries(titles).map(([value, title]) => `<label><input type="radio" name="${name}" value="${value}">${title}</label>`).join('')
}
document.addEventListener('change', (event) => {
  const { name, id, value } = event.target as HTMLInputElement
  chosen[(name || id) as Switch] = value
  show()
})
new EventSource('/saves').addEventListener('message', show)
show()
