import { createServer } from 'node:http'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { ServerFolder } from '../../src/build/server-folder.ts'

/** Serves the tools of a made-up shop to this computer alone. What a person changes lasts until it stops. */
const PORT = Number(process.env.PORT ?? 8797)
const origin = `http://localhost:${PORT}`

const { default: worker } = await import(new ServerFolder(fileURLToPath(new URL('.', import.meta.url))).writeWorker(fileURLToPath(new URL(join('..', '..', '.temp', 'operator'), import.meta.url))))

createServer(async (request, response) => {
  const chunks: Buffer[] = []
  for await (const chunk of request) chunks.push(chunk as Buffer)
  const headers = Object.fromEntries(Object.entries(request.headers).map(([name, value]) => [name, String(value)]))
  const answer: Response = await worker.fetch(new Request(origin + request.url, { method: request.method, headers, body: chunks.length ? Buffer.concat(chunks) : undefined }), { SERVER_URL: origin })
  response.writeHead(answer.status, Object.fromEntries(answer.headers)).end(Buffer.from(await answer.arrayBuffer()))
}).listen(PORT, 'localhost', () => console.info(`The operator's tools are at ${origin}`))
