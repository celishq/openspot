import { LUCIDE } from './lucide.ts'

/** The Lucide icon drawn in place of each SF Symbol name. */
const SYMBOLS: Record<string, string> = {
  'airpodpro.left': 'headphones', 'airpodpro.right': 'headphones', airpods: 'headphones',
  'airpodspro.chargingcase.wireless': 'headphones', 'arrow.clockwise': 'rotate-cw', 'arrow.triangle.branch': 'git-branch',
  'arrow.up.arrow.down': 'arrow-up-down', 'battery.75': 'battery-medium', book: 'book', 'briefcase.fill': 'briefcase',
  calendar: 'calendar', 'calendar.badge.clock': 'calendar-clock', checkmark: 'check', 'checkmark.circle.fill': 'circle-check', 'checkmark.circle': 'circle-check', circle: 'circle', 'clock.fill': 'clock',
  'cup.and.saucer.fill': 'coffee', display: 'monitor', 'dot.radiowaves.up.forward': 'radio-tower', 'equal.square': 'square-equal',
  eyedropper: 'pipette', folder: 'folder', 'gauge.with.dots.needle.33percent': 'gauge', gift: 'gift', hammer: 'hammer',
  headphones: 'headphones', hourglass: 'hourglass', iphone: 'smartphone', laptopcomputer: 'laptop', 'list.bullet.rectangle': 'list',
  macbook: 'laptop', macwindow: 'app-window', mic: 'mic', 'moon.stars.fill': 'moon-star', 'moon.zzz': 'moon-star', mug: 'coffee',
  'party.popper': 'party-popper', 'pencil.tip': 'pencil', 'pencil.tip.crop.circle': 'pen-tool', plus: 'plus',
  'plus.circle.fill': 'circle-plus', 'plus.square.dashed': 'square-dashed', 'rectangle.center.inset.filled': 'app-window',
  'rectangle.inset.filled': 'rectangle-horizontal', 'rectangle.lefthalf.inset.filled': 'panel-left',
  'rectangle.righthalf.inset.filled': 'panel-right', 'scribble.variable': 'signature', signature: 'signature', shippingbox: 'package', 'sofa.fill': 'sofa',
  sparkles: 'sparkles', 'square.and.arrow.up': 'share', 'square.grid.3x3': 'grid-3x3', 'sunrise.fill': 'sunrise',
  translate: 'languages', trash: 'trash-2', 'tray.full': 'inbox', tshirt: 'shirt', video: 'video',
  'app.badge': 'app-window', 'square.grid.2x2.fill': 'layout-grid', 'rectangle.dashed.badge.record': 'screen-share',
  'doc.on.clipboard': 'clipboard', 'doc.on.clipboard.fill': 'clipboard', 'bolt.fill': 'zap', timer: 'timer', paperclip: 'paperclip',
  'doc.text.magnifyingglass': 'file-search', 'safari.fill': 'compass', 'clock.arrow.circlepath': 'history', network: 'globe',
  'folder.fill': 'folder', 'macwindow.on.rectangle': 'app-window', 'keyboard.fill': 'keyboard', 'list.bullet': 'list', terminal: 'terminal', swift: 'code-xml', curlybraces: 'braces', 'doc.richtext': 'file-text',
  'chevron.left': 'chevron-left', 'chevron.right': 'chevron-right', 'chevron.down': 'chevron-down',
  gearshape: 'settings', 'gearshape.2.fill': 'cog', 'hand.tap': 'pointer', accessibility: 'person-standing', 'checkmark.shield': 'shield-check', 'rectangle.on.rectangle': 'copy', photo: 'image', 'chevron.left.forwardslash.chevron.right': 'code', doc: 'file',
  lifepreserver: 'life-buoy', creditcard: 'credit-card', person: 'user', 'person.2': 'users', 'person.3': 'users', 'person.crop.circle': 'circle-user',
  'arrow.up': 'arrow-up', 'arrow.down': 'arrow-down', 'arrow.left': 'arrow-left', 'arrow.right': 'arrow-right', 'arrow.down.circle': 'circle-arrow-down',
  'arrow.up.right': 'arrow-up-right', 'arrow.uturn.backward': 'undo-2', pause: 'pause', play: 'play', stop: 'square', backward: 'skip-back', forward: 'skip-forward',
  'rectangle.portrait.and.arrow.right': 'log-out', xmark: 'x', minus: 'minus', magnifyingglass: 'search', bell: 'bell', tag: 'tag', cart: 'shopping-cart', bag: 'shopping-bag', 'dollarsign.circle': 'circle-dollar-sign',
  dollarsign: 'dollar-sign', eurosign: 'euro', envelope: 'mail', message: 'message-circle', 'bubble.left': 'message-square', phone: 'phone', link: 'link', lock: 'lock',
  key: 'key-round', star: 'star', heart: 'heart', flag: 'flag', bookmark: 'bookmark', pencil: 'pencil', 'square.and.pencil': 'square-pen', 'note.text': 'notebook-text',
  'doc.text': 'file-text', 'chart.bar': 'chart-column', 'chart.line.uptrend.xyaxis': 'chart-line', 'chart.pie': 'chart-pie', cloud: 'cloud', 'cloud.sun': 'cloud-sun',
  'sun.max': 'sun', moon: 'moon', drop: 'droplet', leaf: 'leaf', flame: 'flame', snowflake: 'snowflake', 'server.rack': 'server', externaldrive: 'hard-drive',
  cpu: 'cpu', memorychip: 'memory-stick', wifi: 'wifi', globe: 'globe', 'building.2': 'building-2', house: 'house', map: 'map', mappin: 'map-pin',
  location: 'navigation', airplane: 'plane', car: 'car', 'truck.box': 'truck', wrench: 'wrench', gear: 'settings', 'slider.horizontal.3': 'sliders-horizontal',
  'exclamationmark.triangle': 'triangle-alert', 'exclamationmark.shield': 'shield-alert', 'exclamationmark.circle': 'circle-alert',
  'questionmark.circle': 'circle-question-mark', 'info.circle': 'info', 'xmark.circle': 'circle-x', tray: 'inbox', archivebox: 'archive', paperplane: 'send',
  ticket: 'ticket', ellipsis: 'ellipsis', eye: 'eye', 'eye.slash': 'eye-off', cube: 'box', 'chevron.up': 'chevron-up', banknote: 'banknote', percent: 'percent',
  barcode: 'barcode', qrcode: 'qr-code', 'music.note': 'music', camera: 'camera', film: 'film', gamecontroller: 'gamepad-2', stopwatch: 'timer', alarm: 'alarm-clock',
  command: 'command', number: 'hash', at: 'at-sign',
}

/** The Lucide icon of a file a path names, by its kind. */
const FILES: Record<string, string> = {
  '': 'folder', '.app': 'app-window', '.pdf': 'file-text', '.numbers': 'sheet', '.zip': 'file-archive', '.png': 'file-image',
}

const PLAIN = 'circle-dot'

/** Every Lucide name that an icon may draw. */
export const LUCIDE_NAMES = [...new Set([...Object.values(SYMBOLS), ...Object.values(FILES), 'file', PLAIN])].sort()

/** The names that had no icon of their own while the build ran. */
export const unknownIcons = new Set<string>()

/** The Lucide name for an icon a spot names: an SF Symbol name or a path to a file. */
export function iconName(icon: string): string {
  if (icon.startsWith('/')) return FILES[/[^/.](\.[^/.]+)$/.exec(icon)?.[1].toLowerCase() ?? ''] ?? 'file'
  const name = SYMBOLS[icon] ?? SYMBOLS[icon.replace(/\.(fill|circle|circle\.fill)$/, '')]
  if (!name) unknownIcons.add(icon)
  return name ?? PLAIN
}

/** The SVG of an icon a spot names, with no fixed size; an emoji stays the emoji. */
export function iconSVG(icon: string): string {
  if (/^\p{Extended_Pictographic}/u.test(icon)) return `<span class="f-emoji">${icon.replace(/[<>&"]/g, '')}</span>`
  return LUCIDE[iconName(icon)]
}
