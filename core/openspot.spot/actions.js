export default {
  async hasIcon({ "openspot.item": item }, env) {
    return (await env.setting.get("icon", { spot: item })).trim() !== "";
  },
  async add({ "openspot.item": item }, env) {
    await env.panel.top(item, { select: true });
  },
  async remove({ "openspot.item": item }, env) {
    await env.panel.off(item);
  },
  async share({ "openspot.item": item }, env) {
    await env.spot.share(item);
  },
  async settings({ "openspot.item": item }, env) {
    await env.app.settings({ at: `spot/${item}` });
  },
  async edit({ "openspot.item": item }, env) {
    await env.spot.edit(item);
  },
  async arrange(_, env) {
    await env.panel.edit({ tab: "spots" });
  },
  async stop({ "openspot.item": item }, env) {
    await env.spot.stop(item);
  },
  async delete({ "openspot.item": item }, env) {
    await env.spot.delete(item);
  },
  async "icon.draw"({ "openspot.item": item }, env) {
    await env.icon.draw({ spot: item });
  },
  async "icon.file"({ "openspot.item": item }, env) {
    await env.icon.file({ spot: item });
  },
  async "icon.reset"({ "openspot.item": item }, env) {
    await env.icon.reset({ spot: item });
  },
};
