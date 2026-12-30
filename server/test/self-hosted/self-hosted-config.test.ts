import { expect, it } from 'vitest'
import { selfHostedConfig } from '../../src/self-hosted/self-hosted-config.ts'

const configOf = (SHOP?: string) => selfHostedConfig({ members: {}, roles: {}, settings: {}, databases: { shop: 'SHOP', copy: 'SHOP' } }, { SHOP })

it('reaches a database with no encryption through a Hyperdrive, with each part of its address read', () => {
  const config = configOf('postgres://al%40ice:p%40ss%2F%22@10.0.0.5/shop')
  expect(config).toContain('(name = "SHOP", hyperdrive = (designator = "database SHOP", database = "shop", user = "al@ice", password = "p@ss/\\"", scheme = "postgresql"))')
  expect(config.match(/external = .*/g)).toEqual(['external = (address = "10.0.0.5:5432", tcp = ())),'])
})

it('gives the address itself of a database that asks for encryption, and keeps its password out of the config', () => {
  for (const option of ['sslmode=require', 'ssl=true']) {
    const config = configOf(`postgresql://alice:secret@db.example.com/shop?${option}`)
    expect(config).toContain('(name = "SHOP", fromEnvironment = "SHOP")')
    expect(config).not.toMatch(/secret|external/)
  }
})

it('says which variable holds no address of a Postgres', () => {
  for (const address of [undefined, 'shop', 'mysql://alice@localhost/shop']) expect(() => configOf(address)).toThrow('The database shop has no address. Set SHOP to one such as postgres://user:password@host:5432/shop.')
})
