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

it('reaches the host of a bucket alone, encrypted for https, and keeps its keys out of the config', () => {
  const bucketAt = (RECEIPTS?: string) => selfHostedConfig({ members: {}, roles: {}, settings: {}, files: { receipts: 'RECEIPTS' } }, { RECEIPTS })
  const own = bucketAt('http://key:secret@10.0.0.6:9000/receipts')
  expect(own).toContain('(name = "RECEIPTS", fromEnvironment = "RECEIPTS")')
  expect(own).toContain('(name = "RECEIPTS_BUCKET", service = "bucket RECEIPTS_BUCKET")')
  expect(own).toContain('external = (address = "10.0.0.6:9000", http = ())')
  expect(own).not.toContain('secret')
  expect(bucketAt('https://key:secret@id.r2.cloudflarestorage.com/receipts')).toContain('external = (address = "id.r2.cloudflarestorage.com:443", https = (options = (), tlsOptions = (trustBrowserCas = true)))')
  for (const address of [undefined, 'https://id.r2.cloudflarestorage.com/receipts', 'https://key:secret@s3.example.com', 'https://key:a/b@s3.example.com/receipts']) expect(() => bucketAt(address)).toThrow('The bucket receipts has no address. Set RECEIPTS to one such as')
})

it('says which variable holds no address of a Postgres', () => {
  for (const address of [undefined, 'shop', 'mysql://alice@localhost/shop']) expect(() => configOf(address)).toThrow('The database shop has no address. Set SHOP to one such as postgres://user:password@host:5432/shop.')
})
