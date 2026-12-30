import { expect, it } from 'vitest'
import { connectionTo, PostgresAddress } from '../../src/databases/postgres-address.ts'

const at = (options: string) => `postgres://al%40ice:p%40ss@db.example.com/shop${options}`

it('reads each part of an address, and takes none of another kind', () => {
  const { host, user, password, database } = PostgresAddress.of(at('')) ?? {}
  expect([host, user, password, database]).toEqual(['db.example.com:5432', 'al@ice', 'p@ss', 'shop'])
  for (const text of [undefined, '', 'shop', 'mysql://alice@localhost/shop', 'postgres:///shop']) expect(PostgresAddress.of(text)).toBeUndefined()
})

it('asks for encryption by each option that says so, and keeps the others', () => {
  const plain = ['', '?sslmode=disable', '?ssl=false', '?ssl=0', '?sslmode=disable&ssl=true']
  const encrypted = ['?sslmode=require', '?sslmode=verify-full', '?ssl=true', '?ssl=1', '?sslnegotiation=direct']
  for (const options of plain) expect([PostgresAddress.of(at(options))?.isEncrypted, connectionTo(at(options))], options).toEqual([false, { connectionString: at('?sslmode=disable') }])
  for (const options of encrypted) expect([PostgresAddress.of(at(options))?.isEncrypted, connectionTo(at(options))], options).toEqual([true, { connectionString: at('?sslmode=verify-full') }])
  expect(connectionTo(at('?application_name=spots&ssl=true'))).toEqual({ connectionString: at('?application_name=spots&sslmode=verify-full') })
})

it('takes the parts of a Hyperdrive alone, whose password can break its URL', () => {
  const parts = { host: 'shop.hyperdrive.local', port: 5432, user: 'alice', password: 'p@ss', database: 'shop' }
  expect(connectionTo({ ...parts, connectionString: 'postgres://alice:p@ss@shop.hyperdrive.local:5432/shop' } as Hyperdrive)).toEqual(parts)
})
