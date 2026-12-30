import { type Config, variablesOf } from '../config.ts'

/** The compatibility date of the Workers runtime that the server is written for. */
const DATE = '2026-06-01'

const text = (value: string) => JSON.stringify(value)
const list = (items: string[]) => `[\n${items.map((item) => `        ${item},\n`).join('')}      ]`

/** A binding to `entrypoint` of the service `name`, which gets `props`. */
const service = (name: string, entrypoint: string, props: Record<string, unknown>) => `(name = ${text(name)}, entrypoint = ${text(entrypoint)}, props = (json = ${text(JSON.stringify(props))}))`

const WORKFLOW = service('workflows', 'WorkflowBinding', { workflow: 'jobs' })

/**
 * The `.capnp` config of a `workerd` that runs a server as `config` says, with all that Cloudflare gives it from a `wrangler.toml`: its accounts and jobs,
 * kept on the disk `data`, its rate limit, and each variable that `config` names, from the environment.
 */
export function selfHostedConfig(config: Config): string {
  const bindings = [
    '(name = "ACCOUNTS", durableObjectNamespace = "KnownAccount")',
    '(name = "JOB_RECORDS", durableObjectNamespace = "JobRecords")',
    `(name = "JOBS", wrapped = (moduleName = "cloudflare-internal:workflows-api", innerBindings = [(name = "fetcher", service = ${WORKFLOW})]))`,
    `(name = "LIMIT", service = ${service('limits', 'RateLimit', { namespace: '1', limit: 5, period: 60 })})`,
    ...variablesOf(config).map((name) => `(name = ${text(name)}, fromEnvironment = ${text(name)})`),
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
  ],
  sockets = [(name = "http", service = "server")],
);
`
}
