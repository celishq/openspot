/** The actions that every thing has, whichever spot put it in front of the person: a file is copied, shows in Finder, opens,
 * gives its path, or is pasted into the app in front; a link opens, is copied or is pasted; a text or a colour is copied or pasted. A paste
 * leaves the clipboard as it was. Openspot ranks them by the person's order of
 * each type, so they come first unless the person moves another action up. */

/** Runs an `openspot` command, and fails with what it printed when it fails. */
function run(words, stdin) {
  const ran = openspot.call(words, stdin)
  if (ran.code !== 0) throw new Error((ran.stderr || ran.stdout || "").trim() || `Openspot could not run ${words.join(" ")}.`)
  return ran.stdout
}

/** Copies a text and says so with a toast. */
function copy(text, words) {
  run(["clipboard", "copy"], text)
  run(["notify", words])
}

export default {
  file({ file }) {
    run(["clipboard", "copy", file])
    run(["notify", "Copied."])
  },
  reveal({ file }) {
    run(["file", "open", "--reveal", file])
  },
  path({ file }) {
    copy(file, "Copied the path.")
  },
  open({ file }) {
    run(["file", "open", file])
  },
  paste({ file }) {
    run(["clipboard", "paste", file])
  },
  "paste-text"({ text }) {
    run(["clipboard", "paste", "--text", text])
  },
  "paste-link"({ url }) {
    run(["clipboard", "paste", "--text", url])
  },
  link({ url }) {
    run(["browser", "open", url])
  },
  url({ url }) {
    copy(url, "Copied the link.")
  },
  copy({ text }) {
    copy(text, "Copied.")
  },
};
