import { FRAME, STATES } from './states.ts'

const SWITCHES = {
  theme: { dark: 'Dark', light: 'Light' },
  width: { wide: 'Wide', phone: 'Phone' },
  wall: { none: 'No wallpaper', navy: 'Navy', dawn: 'Dawn', mountain: 'Mountain', shore: 'Shore' },
  server: { fast: 'Fast server', slow: 'Slow server' },
}
type Switch = keyof typeof SWITCHES

const at = <E = HTMLElement>(selector: string) => document.querySelector(selector) as E
const [states, says, stage, page, picture] = [at<HTMLSelectElement>('#state'), at('#says'), at('main'), at<HTMLIFrameElement>('iframe'), at<HTMLImageElement>('img')]
const frames: string[] = await (await fetch('/frames')).json()
const chosen: Record<Switch | 'state', string> = { theme: 'dark', width: 'wide', wall: 'none', server: 'fast', state: 'board', ...Object.fromEntries(new URLSearchParams(location.hash.slice(1))) }

function options(): void {
  const group = (label: string, of: [string, string][]) => `<optgroup label="${label}">${of.map(([name, title]) => `<option value="${name}"${name === chosen.state ? ' selected' : ''}>${title}</option>`).join('')}</optgroup>`
  states.innerHTML = group('States', Object.entries(STATES).map(([name, { title }]) => [name, title])) + group('Beside the app', frames.map((name) => [FRAME + name, name]))
}

function show(): void {
  options()
  history.replaceState(null, '', `#${new URLSearchParams(chosen)}`)
  const { state, theme, width, wall, server } = chosen
  for (const input of document.querySelectorAll<HTMLInputElement>('fieldset input')) input.checked = chosen[input.name as Switch] === input.value
  stage.dataset.width = width
  says.textContent = state.startsWith(FRAME) ? "The page, beside the app's own picture." : 'The real page, with a made-up server. You can press everything.'
  page.src = `/page?${new URLSearchParams({ state, theme, wall, server })}`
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
