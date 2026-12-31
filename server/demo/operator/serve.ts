import { mkdirSync, rmSync, writeFileSync } from 'node:fs'
import { createServer } from 'node:http'
import { fileURLToPath } from 'node:url'
import { SelfHostedServer } from '../../src/self-hosted/self-hosted-server.ts'
import { membersOf, type Person, person, request } from '../../src/testing/person.ts'

/** Serves the tools of a made-up shop to this computer alone, to each person at an address of their own, which signs what they send. What they change lasts until it stops. */
const PORT = Number(process.env.PORT ?? 8795)
const temp = fileURLToPath(new URL(`../../.temp/operator-${PORT}/`, import.meta.url))
const [sam, lee] = [person(), person()]

rmSync(temp, { recursive: true, force: true })
mkdirSync(temp, { recursive: true })
writeFileSync(`${temp}people.toml`, membersOf({ sam, lee }))
const server = new SelfHostedServer(fileURLToPath(new URL('.', import.meta.url)), { listen: 'localhost:0', out: `${temp}out`, data: `${temp}data`, more: [`${temp}people.toml`], log: 'ignore' })
for (const signal of ['SIGINT', 'SIGTERM'] as const) process.once(signal, () => void server.stop('SIGKILL').then(() => process.exit()))
const inner = `http://localhost:${await server.start()}`

/** Opens the server at `port` as `who`. */
const open = (who: Person, port: number) => new Promise<void>((resolve, reject) => {
  createServer(async (asked, answer) => {
    const chunks: Buffer[] = []
    for await (const chunk of asked) chunks.push(chunk as Buffer)
    const isRead = asked.method === 'GET' || asked.method === 'HEAD'
    const given = await fetch(request(asked.method ?? 'GET', inner + asked.url, isRead ? null : Buffer.concat(chunks).toString(), who))
    const headers = [...given.headers].filter(([name]) => !['content-encoding', 'content-length', 'transfer-encoding'].includes(name))
    answer.writeHead(given.status, Object.fromEntries(headers))
    for await (const chunk of (given.body ?? []) as AsyncIterable<Uint8Array>) answer.write(chunk)
    answer.end()
  }).once('error', reject).listen(port, 'localhost', resolve)
})

await Promise.all([open(sam, PORT), open(lee, PORT + 10)])
console.info(`Sam, support:             http://localhost:${PORT}\nLee, who approves refunds: http://localhost:${PORT + 10}\nPress Control-C to stop.`)
await server.ended()
