import { createServer, type Server } from 'node:http'
import type { AddressInfo } from 'node:net'
import type { server } from '../../src/server.ts'

export type Worker = ReturnType<typeof server>

/** A worker on a port of this computer, with `env` and its own address as `SERVER_URL`. */
export class Site {
  worker?: Worker
  private readonly http: Server

  constructor(env: Record<string, unknown> = {}) {
    this.http = createServer(async (request, response) => {
      const chunks: Buffer[] = []
      for await (const chunk of request) chunks.push(chunk)
      const headers = Object.fromEntries(Object.entries(request.headers).map(([name, value]) => [name, String(value)]))
      const answer = await this.worker?.fetch(new Request(this.origin + request.url, { method: request.method, headers, body: chunks.length ? Buffer.concat(chunks) : undefined }), { ...env, SERVER_URL: this.origin } as never)
      response.writeHead(answer?.status ?? 500, Object.fromEntries(answer?.headers ?? []))
      for await (const chunk of (answer?.body ?? []) as AsyncIterable<Uint8Array>) response.write(chunk)
      response.end()
    })
  }

  get origin(): string {
    return `http://localhost:${(this.http.address() as AddressInfo).port}`
  }

  open(): Promise<void> {
    return new Promise((resolve) => this.http.listen(0, 'localhost', resolve))
  }

  close(): void {
    this.http.close()
  }
}
