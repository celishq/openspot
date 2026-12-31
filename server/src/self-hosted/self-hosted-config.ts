import { type Config, variablesOf } from '../config.ts'
import { Bucket, wayTo } from '../files/bucket.ts'
import { PostgresAddress } from '../databases/postgres-address.ts'

/** The compatibility date of the Workers runtime that the server is written for. */
const DATE = '2026-06-01'

const text = (value: string) => JSON.stringify(value)
const list = (items: string[]) => `[\n${items.map((item) => `        ${item},\n`).join('')}      ]`

/** What the config holds for a database or a bucket: its binding, and the service that reaches it when it needs one. */
type Entry = { binding: string; service?: string }

/**
 * The entry of the database `name`, whose address is the variable `variable` of `env`. One with no encryption is a Hyperdrive, which opens a private
 * address to nothing but its queries. A Hyperdrive of `workerd` can't encrypt, so any other goes by its address, which the server's network then has to reach.
 */
function databaseEntry(name: string, variable: string, env: NodeJS.ProcessEnv): Entry {
  const address = PostgresAddress.of(env[variable])
  if (!address) throw new Error(`The database ${name} has no address. Set ${variable} to one such as postgres://user:password@host:5432/${name}.`)
  if (address.isEncrypted) return { binding: `(name = ${text(variable)}, fromEnvironment = ${text(variable)})` }
  const service = text(`database ${variable}`)
  return {
    binding: `(name = ${text(variable)}, hyperdrive = (designator = ${service}, database = ${text(address.database)}, user = ${text(address.user)}, password = ${text(address.password)}, scheme = "postgresql"))`,
    service: `(name = ${service}, external = (address = ${text(address.host)}, tcp = ()))`,
  }
}

/** The entry of the bucket `name`, whose address is the variable `variable` of `env`: a way to its host alone, which can be a private one. */
function bucketEntry(name: string, variable: string, env: NodeJS.ProcessEnv): Entry {
  const { address } = Bucket.in(env, name, variable)
  const service = text(`bucket ${variable}`)
  return {
    binding: `(name = ${text(wayTo(variable))}, service = ${service})`,
    service: `(name = ${service}, external = (address = ${text(address.host)}, ${address.isEncrypted ? 'https = (options = (), tlsOptions = (trustBrowserCas = true))' : 'http = ()'}))`,
  }
}

/** A binding to `entrypoint` of the service `name`, which gets `props`. */
const service = (name: string, entrypoint: string, props: Record<string, unknown>) => `(name = ${text(name)}, entrypoint = ${text(entrypoint)}, props = (json = ${text(JSON.stringify(props))}))`

const WORKFLOW = service('workflows', 'WorkflowBinding', { workflow: 'jobs' })

/**
 * The `.capnp` config of a `workerd` that runs a server as `config` says, with all that Cloudflare gives it from a `wrangler.toml`: its accounts and jobs,
 * kept on the disk `data`, its rate limit, each variable that `config` names, from the environment,
 * and each database and bucket, whose address `env` holds; throws for one that it doesn't. The text can hold a password.
 */
export function selfHostedConfig(config: Config, env: NodeJS.ProcessEnv): string {
  const entries = (places: Record<string, string> | undefined, entry: typeof databaseEntry) => [...new Map(Object.entries(places ?? {}).map(([name, variable]) => [variable, entry(name, variable, env)])).values()]
  const places = [...entries(config.databases, databaseEntry), ...entries(config.files, bucketEntry)]
  const bindings = [
    '(name = "ACCOUNTS", durableObjectNamespace = "KnownAccount")',
    '(name = "JOB_RECORDS", durableObjectNamespace = "JobRecords")',
    '(name = "RUNS", durableObjectNamespace = "AutomaticRuns")',
    `(name = "JOBS", wrapped = (moduleName = "cloudflare-internal:workflows-api", innerBindings = [(name = "fetcher", service = ${WORKFLOW})]))`,
    `(name = "LIMIT", service = ${service('limits', 'RateLimit', { namespace: '1', limit: 5, period: 60 })})`,
    ...variablesOf(config).map((name) => `(name = ${text(name)}, fromEnvironment = ${text(name)})`),
    ...places.map(({ binding }) => binding),
  ]
  return `using Workerd = import "/workerd/workerd.capnp";
const config :Workerd.Config = (
  services = [
    (name = "server", worker = (
      modules = [(name = "index.js", esModule = embed "index.js")],
      compatibilityDate = ${text(DATE)},
      compatibilityFlags = ["nodejs_compat"],
      durableObjectNamespaces = [
        (className = "KnownAccount", uniqueKey = "KnownAccount", enableSql = true),
        (className = "JobRecords", uniqueKey = "JobRecords", enableSql = true),
        (className = "AutomaticRuns", uniqueKey = "AutomaticRuns", enableSql = true),
      ],
      durableObjectStorage = (localDisk = "data"),
      workflowsEngine = (
        actorClass = (name = "workflows", entrypoint = "Engine"),
        workflows = [(className = "Job", name = "jobs", bindingService = ${WORKFLOW})],
      ),
      bindings = ${list(bindings)},
    )),
    (name = "workflows", worker = (
      modules = [(name = "workflows.js", bundled = "/workerd/workflows.js")],
      compatibilityDate = ${text(DATE)},
      durableObjectStorage = (localDisk = "data"),
      bindings = [(name = "workflow:jobs", durableObjectNamespace = (className = "miniflare-workflows-jobs", serviceName = "server"))],
    )),
    (name = "limits", worker = (
      modules = [(name = "ratelimit.js", bundled = "/workerd/ratelimit.js")],
      compatibilityDate = ${text(DATE)},
    )),
    (name = "data", disk = (writable = true)),
${places.flatMap(({ service }) => (service ? [`    ${service},\n`] : [])).join('')}  ],
  sockets = [(name = "http", service = "server")],
);
`
}
