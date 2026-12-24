export default {
  async hasIcon({ "openspot.item": item }, env) {
    return (await env.setting.get("icon", { spot: item })).trim() !== "";
  },
  async isInStore({ "openspot.item": item }, env) {
    const releases = await env.store.releases({ json: true }).catch(() => "[]");
    return JSON.parse(releases || "[]").some((release) => release.spot === item && release.state === "approved");
  },
  async unpublish({ "openspot.item": item }, env) {
    await env.store.remove(item);
  },
  async add({ "openspot.item": item }, env) {
    await env.panel.top(item, { select: true });
  },
  async remove({ "openspot.item": item }, env) {
    await env.panel.off(item);
  },
  async desktop({ "openspot.item": item }, env) {
    await env.setting.set("desktop", "true", { spot: item });
  },
  async front({ "openspot.item": item }, env) {
    await env.setting.set("desktop-front", "true", { spot: item });
  },
  async back({ "openspot.item": item }, env) {
    await env.setting.set("desktop-front", "false", { spot: item });
  },
  async leave({ "openspot.item": item }, env) {
    await env.setting.set("desktop", "false", { spot: item });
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
