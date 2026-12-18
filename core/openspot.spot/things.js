/** The actions that every thing has, whichever spot put it in front of the person: a file is copied, shows in Finder, opens,
 * gives its path, or is pasted into the app in front; a link opens, is copied or is pasted; a text or a colour is copied or pasted. A paste
 * leaves the clipboard as it was. Openspot ranks them by the person's order of
 * each type, so they come first unless the person moves another action up. */

/** Copies a text and says so with a toast. */
async function copy(env, text, words) {
  await env.clipboard.copy(undefined, { stdin: text })
  await env.notify(words)
}

export default {
  async file({ file }, env) {
    await env.clipboard.copy(file)
    await env.notify("Copied.")
  },
  async reveal({ file }, env) {
    await env.file.open(file, { reveal: true })
  },
  async path({ file }, env) {
    await copy(env, file, "Copied the path.")
  },
  async open({ file }, env) {
    await env.file.open(file)
  },
  async paste({ file }, env) {
    await env.clipboard.paste(file)
  },
  async "paste-text"({ text }, env) {
    await env.clipboard.paste(undefined, { text })
  },
  async "paste-link"({ url }, env) {
    await env.clipboard.paste(undefined, { text: url })
  },
  async link({ url }, env) {
    await env.browser.open(url)
  },
  async url({ url }, env) {
    await copy(env, url, "Copied the link.")
  },
  async copy({ text }, env) {
    await copy(env, text, "Copied.")
  },
};
