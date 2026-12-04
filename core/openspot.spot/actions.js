export default {
  async hasIcon({ item }, env) {
    return (await env.setting.get("icon", { spot: item })).trim() !== "";
  },
  async isOffPanel({ item }, env) {
    return JSON.parse(await env.panel.list({ json: true })).some((spot) => spot.id === item && !spot.panel);
  },
  async add({ item }, env) {
    await env.panel.top(item);
    await env.spot.open(item, { select: true });
  },
  async share({ item }, env) {
    await env.spot.share(item);
  },
  async settings({ item }, env) {
    await env.app.settings({ at: `spot/${item}` });
  },
  async edit({ item }, env) {
    await env.spot.edit(item);
  },
  async arrange(_, env) {
    await env.panel.edit();
  },
  async delete({ item }, env) {
    await env.spot.delete(item);
  },
  async "icon.draw"({ item }, env) {
    await env.icon.draw({ spot: item });
  },
  async "icon.file"({ item }, env) {
    await env.icon.file({ spot: item });
  },
  async "icon.reset"({ item }, env) {
    await env.icon.reset({ spot: item });
  },
};
