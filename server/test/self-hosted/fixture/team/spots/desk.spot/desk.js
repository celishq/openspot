export default {
  ring: async (_, env) => [{ item: "bell", title: (await env.limit()) ? await env.setting.get("key") : "Too often" }],
}
