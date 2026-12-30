declare module 'pg' {
  export class Client {
    constructor(options: { connectionString?: string; host?: string; port?: number; user?: string; password?: string; database?: string; connectionTimeoutMillis?: number; query_timeout?: number })
    on(event: 'error', heard: (error: Error) => void): void
    connect(): Promise<void>
    query(query: string | { text: string; values: unknown[]; queryMode: 'extended' }): Promise<{ rows: Record<string, unknown>[] }>
    end(): Promise<void>
  }
}
