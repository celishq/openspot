import { type Config, variablesOf } from '../config.ts'

/** The compatibility date of the Workers runtime that the server is written for. */
const DATE = '2026-06-01'

const text = (value: string) => JSON.stringify(value)
const list = (items: string[]) => `[\n${items.map((item) => `        ${item},\n`).join('')}      ]`

/** A database as the config holds it: its binding, and the service that reaches it when it needs one. */
type Reached = { binding: string; service?: string }

/**
 * The database `name`, whose address is the variable `variable` of `env`. One that asks for no encryption is a Hyperdrive, which opens a private
 * address to nothing but its queries. A Hyperdrive of `workerd` can't encrypt, so any other goes by its address, which the server's network then has to reach.
 */
function reached(name: string, variable: string, env: NodeJS.ProcessEnv): Reached {
  const address = env[variable]
  const url = address && URL.canParse(address) ? new URL(address) : undefined
  if (!url || !/^postgres(ql)?:$/.test(url.protocol) || !url.hostname) throw new Error(`The database ${name} has no address. Set ${variable} to one such as postgres://user:password@host:5432/${name}.`)
  if ((url.searchParams.get('sslmode') ?? 'disable') !== 'disable') return { binding: `(name = ${text(variable)}, fromEnvironment = ${text(variable)})` }
  const [database, user, password] = [url.pathname.slice(1), url.username, url.password].map((part) => text(decodeURIComponent(part)))
  return {
    binding: `(name = ${text(variable)}, hyperdrive = (designator = ${text(`database ${variable}`)}, database = ${database}, user = ${user}, password = ${password}, scheme = "postgresql"))`,
    service: `(name = ${text(`database ${variable}`)}, external = (address = ${text(`${url.hostname}:${url.port || 5432}`)}, tcp = ()))`,
  }
}

/** A binding to `entrypoint` of the service `name`, which gets `props`. */
const service = (name: string, entrypoint: string, props: Record<string, unknown>) => `(name = ${text(name)}, entrypoint = ${text(entrypoint)}, props = (json = ${text(JSON.stringify(props))}))`

const WORKFLOW = service('workflows', 'WorkflowBinding', { workflow: 'jobs' })

/**
 * The `.capnp` config of a `workerd` that runs a server as `config` says, with all that Cloudflare gives it from a `wrangler.toml`: its accounts and jobs,
 * kept on the disk `data`, its rate limit, each variable that `config` names, from the environment,
 * and each database, whose address `env` holds; throws for one that it doesn't. The text can hold a password.
 */
export function selfHostedConfig(config: Config, env: NodeJS.ProcessEnv): string {
  const databases = [...new Map(Object.entries(config.databases ?? {}).map(([name, variable]) => [variable, reached(name, variable, env)])).values()]
  const bindings = [
    '(name = "ACCOUNTS", durableObjectNamespace = "KnownAccount")',
    '(name = "JOB_RECORDS", durableObjectNamespace = "JobRecords")',
    `(name = "JOBS", wrapped = (moduleName = "cloudflare-internal:workflows-api", innerBindings = [(name = "fetcher", service = ${WORKFLOW})]))`,
    `(name = "LIMIT", service = ${service('limits', 'RateLimit', { namespace: '1', limit: 5, period: 60 })})`,
    ...variablesOf(config).map((name) => `(name = ${text(name)}, fromEnvironment = ${text(name)})`),
    ...databases.map(({ binding }) => binding),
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
${databases.flatMap(({ service }) => (service ? [`    ${service},\n`] : [])).join('')}  ],
  sockets = [(name = "http", service = "server")],
);
`
}
