export default {
  once: (_, env) => env.tasks.go({ job: "once" }),
}
