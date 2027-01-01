import { existsSync, readFileSync } from 'node:fs'
import { hexKey } from '../nostr/key.ts'
import { parse, type TomlTable, type TomlValue } from 'smol-toml'
import { ANYONE, type Config, type Role, type Value } from '../config.ts'
import { TimeZone } from '../time-zone.ts'
import { AUTOMATIC, EVERY_SPOT, SPOT_MEMBER } from '../automatic/words.ts'
import { Grant } from '../access/grant.ts'
import { Log } from '../log.ts'
import { EMAIL, type EntityFacts, KINDS } from '../entities/entity.ts'
import type { SpotFolder } from './spot-folder.ts'
import { isTable, mapped } from '../toml.ts'

const fail = (why: string): never => {
  throw new Error(`server.toml: ${why}`)
}

function tableOf(value: TomlValue | undefined, name: string, keys?: string[]): TomlTable {
  if (value === undefined) return {}
  if (!isTable(value)) return fail(`${name} is not a table.`)
  const unknown = keys && Object.keys(value).find((key) => !keys.includes(key))
  return unknown ? fail(`${name} takes ${keys.join(', ')}, and got ${unknown}.`) : value
}

function textsOf(value: TomlValue | undefined, name: string): string[] {
  if (value === undefined) return []
  return Array.isArray(value) && value.every((each) => typeof each === 'string') ? (value as string[]) : fail(`${name} is not a list of texts.`)
}

function memberOf(name: string, value: TomlValue): string | string[] {
  if (name.startsWith(SPOT_MEMBER)) return fail(`no member can be named ${name}, which names a spot.`)
  if (Array.isArray(value) && value.length) return value.flatMap((each) => memberOf(name, each))
  const id = typeof value === 'string' ? hexKey(value) : ''
  return /^[0-9a-f]{64}$/.test(id) ? id : fail(`the member ${name} is not an account id of 64 hex characters, or an npub.`)
}

function checkGrant(text: string, role: string, spots: Record<string, SpotFolder>): void {
  const { spot, action, through } = new Grant(text)
  if (through !== undefined) {
    if (!Object.hasOwn(spots, through)) fail(`the role ${role} can ${text}, and this server has no spot ${through}.`)
    if (spot !== undefined && !spots[through].binds(spot)) fail(`the role ${role} can ${text}, and ${through} has no binding to ${spot}.`)
  }
  if (spot === undefined) return
  if (!Object.hasOwn(spots, spot)) fail(`the role ${role} can ${text}, and this server has no spot ${spot}.`)
  if (action !== undefined && AUTOMATIC.includes(action)) {
    if (role === ANYONE) fail(`anyone can ${text}, which would show its automatic runs to everybody. Give it to a role with members.`)
    if (spots[spot].automatic.includes(action)) return
  }
  if (action !== undefined && !Object.hasOwn(spots[spot].inputs, action)) fail(`the role ${role} can ${text}, and ${spot} has no action ${action}.`)
}

function roleOf(name: string, value: TomlValue, members: Config['members'], spots: Record<string, SpotFolder>): Role {
  const table = tableOf(value, `[roles.${name}]`, name === ANYONE ? ['can'] : ['members', 'can'])
  const role = { members: textsOf(table.members, `members of ${name}`), can: textsOf(table.can, `can of ${name}`) }
  for (const member of role.members.filter((each) => each.startsWith(SPOT_MEMBER) && each !== EVERY_SPOT)) {
    if (!Object.hasOwn(spots, member.slice(SPOT_MEMBER.length))) fail(`the role ${name} names ${member}, and this server has no such spot.`)
  }
  const stranger = role.members.find((member) => !member.startsWith(SPOT_MEMBER) && !Object.hasOwn(members, member))
  if (stranger) fail(`the role ${name} names ${stranger}, whom [members] does not.`)
  for (const grant of role.can) checkGrant(grant, name, spots)
  return role
}

function settingOf(value: TomlValue, name: string): Value {
  if (typeof value === 'string') return value
  const { env, default: other } = tableOf(value, name, ['env', 'default'])
  if (typeof env !== 'string' || !/^\w+$/.test(env)) return fail(`${name} is not a text or { env = "NAME" }.`)
  if (other !== undefined && typeof other !== 'string') return fail(`the default of ${name} is not a text.`)
  return other === undefined ? { env } : { env, default: other }
}

/** The settings that the server gives `spot`, each one it declares; a secret comes only from a variable, and each secret needs one. */
function settingsOf(spot: string, value: TomlValue | undefined, { settings }: SpotFolder): Record<string, Value> {
  const given = mapped(tableOf(value, `[settings.${spot}]`), (name, each) => {
    if (!Object.hasOwn(settings, name)) fail(`[settings.${spot}] gives ${name}, and ${spot} has no such setting.`)
    const read = settingOf(each, `${name} of [settings.${spot}]`)
    if (settings[name].type === 'secret' && (typeof read === 'string' || read.default !== undefined)) fail(`${name} of ${spot} is a secret. Name the variable that holds it, such as { env = "${name.toUpperCase()}" }.`)
    return read
  })
  const missing = Object.keys(settings).find((name) => settings[name].type === 'secret' && !Object.hasOwn(given, name))
  if (missing) fail(`${spot} needs the secret ${missing}. Give it in [settings.${spot}].`)
  return given
}

/** The variable that holds the address of the database or the bucket `name`, as `kind` says; the address holds a password, so the file never does. */
const placeOf = (kind: string) => (name: string, value: TomlValue): string => {
  const { env } = isTable(value) ? tableOf(value, `the ${kind} ${name}`, ['env']) : {}
  return typeof env === 'string' && /^\w+$/.test(env) ? env : fail(`the ${kind} ${name} is not { env = "NAME" }. Its address holds a password, so keep it in a variable.`)
}

/** What `[entities.<name>]` says, whose name is no spot's, since both have a place of their own on the board. */
function entityOf(name: string, value: TomlValue, spots: Record<string, SpotFolder>): EntityFacts {
  const at = `[entities.${name}]`
  const { title = name, detail, icon, key, list } = tableOf(value, at, ['title', 'detail', 'icon', 'key', 'list'])
  if (!/^[a-z][a-z0-9]*(-[a-z0-9]+)*$/.test(name)) return fail(`${at} takes a name of lowercase letters, such as customer.`)
  if (KINDS.includes(name)) return fail(`${at} has the name of a kind of value that an action takes. Rename it.`)
  if (Object.hasOwn(spots, name)) return fail(`${at} has the name of a spot. Rename one of them.`)
  if (typeof title !== 'string' || (detail !== undefined && typeof detail !== 'string') || (icon !== undefined && typeof icon !== 'string')) return fail(`title, detail and icon of ${at} are texts.`)
  if (list !== undefined && (typeof list !== 'string' || !Object.hasOwn(spots, list))) return fail(`list of ${at} names no spot of this server.`)
  const words = { title, ...(detail === undefined ? {} : { detail }), ...(icon === undefined ? {} : { icon }), ...(list === undefined ? {} : { list }) }
  if (key === 'email') return { ...words, key: EMAIL, isLoose: true }
  const { pattern } = isTable(key ?? '') ? tableOf(key, `key of ${at}`, ['pattern']) : {}
  if (typeof pattern !== 'string') return fail(`key of ${at} is not "email" or { pattern = "…" }.`)
  try {
    new RegExp(`^(?:${pattern})$`, 'u')
  } catch {
    return fail(`the pattern of ${at} is no regular expression.`)
  }
  return { ...words, key: pattern }
}

/** The name of the time zone that `value` is. */
const zoneOf = (value: TomlValue): string => (typeof value === 'string' && TimeZone.has(value) ? value : fail(`timezone takes the name of a time zone, such as Europe/Berlin, and got ${String(value)}.`))

/** The value `name` when the file has one, checked by `fits` where it is written; a variable is checked when it is read. */
function checkedOf(value: TomlValue | undefined, name: string, fits: (text: string) => boolean, takes: string): Value | undefined {
  if (value === undefined) return undefined
  const read = settingOf(value, name)
  const text = typeof read === 'string' ? read : read.default
  return text === undefined || fits(text) ? read : fail(`${name} takes ${takes}, and got ${text}.`)
}

/** What the tables of a `server.toml` say, checked against its `spots`; throws with why on a key, a name or a value that doesn't fit. */
export function configOf(toml: TomlTable, spots: Record<string, SpotFolder>): Config {
  const { url, members, roles, settings, databases, files, entities, timezone, log } = tableOf(toml, 'the file', ['url', 'members', 'roles', 'settings', 'databases', 'files', 'entities', 'timezone', 'log'])
  const named = mapped(tableOf(members, '[members]'), memberOf)
  const given = tableOf(settings, '[settings]', Object.keys(spots))
  return {
    url: checkedOf(url, 'url', (text) => /^https?:\/\//.test(text) && URL.canParse(text), 'an address such as https://spots.example.com'),
    members: named,
    roles: mapped(tableOf(roles, '[roles]'), (name, role) => roleOf(name, role, named, spots)),
    settings: Object.fromEntries(Object.entries(spots).map(([id, names]) => [id, settingsOf(id, given[id], names)])),
    databases: mapped(tableOf(databases, '[databases]'), placeOf('database')),
    ...(files === undefined ? {} : { files: mapped(tableOf(files, '[files]'), placeOf('bucket')) }),
    ...(entities === undefined ? {} : { entities: mapped(tableOf(entities, '[entities]'), (name, value) => entityOf(name, value, spots)) }),
    ...(timezone === undefined ? {} : { timezone: zoneOf(timezone) }),
    log: checkedOf(tableOf(log, '[log]', ['to']).to, 'to of [log]', Log.takes, 'stdout or an https address'),
  }
}

function merged(under: TomlTable, over: TomlTable): TomlTable {
  const pairs = Object.entries(over).map(([key, value]): [string, TomlValue] => {
    const below = Object.hasOwn(under, key) ? under[key] : undefined
    return [key, isTable(value) && isTable(below) ? merged(below, value) : value]
  })
  return { ...under, ...Object.fromEntries(pairs) }
}

/** The tables of the first of `files`, with those of each next one that exists over them, key by key. */
export function tomlOf(files: string[]): TomlTable {
  return files.filter((file, index) => index === 0 || existsSync(file)).map((file) => parse(readFileSync(file, 'utf8'))).reduce(merged)
}
