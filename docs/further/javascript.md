# Write it in JavaScript

A spot can be one JavaScript file that runs inside Openspot, so it answers in the same keystroke.

Use JavaScript for a spot that answers on each key, such as a calculator in search. A script that starts a program or
reads files is better in shell.

## Answer each word with a function

A `.js` spot is an object that `export default` gives. Each word is a function of it, and its return value is the
answer. Tip shows three totals as people type `tip 42`, with a 15, 20 and 25% tip, and copies the one they press. Name the file in `spot.toml`:

```toml
main = "tip.js"
title = "Tip"
icon = "percent"

[uses]
clipboard = "Copies the total you pick."

[on]
search = true
```

`tip.js`:

```js
export default {
  search(input) {
    const query = input["openspot.query"]
    if (!/^tip [0-9.]+$/.test(query)) return
    const bill = Number(query.slice(4))
    return [15, 20, 25].map((share) => {
      const total = (bill * (1 + share / 100)).toFixed(2)
      return { item: total, title: total, detail: `${bill} with a ${share}% tip` }
    })
  },
  press(input) {
    openspot.call(["clipboard", "copy"], input["openspot.item"])
  },
}
```

When people type `tip 42`, the items 48.30, 50.40 and 52.50 show in the same keystroke. Don't make `tip.js`
executable: an executable `.js` file runs as a program, as a script does.

A function gets the inputs by name, such as `input["openspot.query"]`. A number, a `bool` or a list arrives as a number,
a boolean or an array.

## Choose what a function returns

What a function returns decides what Openspot shows:

| It returns              | Openspot shows                                                       |
| ----------------------- | -------------------------------------------------------------------- |
| An array of objects     | One block for each object, with its keys as lines, such as `item`.  |
| A string                | The lines in it, as a script prints them.                            |
| Another object          | The action's outputs, as an `out=` block: each key is one output.    |
| Nothing                 | Nothing. The panel closes after a press.                             |

A function can also return a promise of any of these. When a function throws, it fails with its message, as a script
that prints `error=` does.

## Run an openspot command

Use this to copy, notify, fetch or reach anything else that a script reaches with an `openspot` command. A function
gets `env` as its second argument, and each command is a method of it:

```text
async press(input, env) {
  await env.notify("Uploading 3 files.", { id: "upload" })
}
```

Each call waits, gives back what the command printed, and throws when it fails. A command needs its
[use](../reference/spot-toml.md#uses), as in a script.

To answer in the same keystroke, call `openspot.call(words, stdin)` instead. It runs the command at once and gives back
`{ stdout, stderr, code }`. Use it also for a command that reads stdin, such as `clipboard copy`.

`openspot.blocks(text)` reads what a command printed as one object per block. Each value is unescaped, and a repeated
key, such as `file`, becomes a list.

`env` holds these:

| Name                              | Is                                                                            |
| --------------------------------- | ----------------------------------------------------------------------------- |
| `env.<noun>.<verb>(...)`          | An `openspot` command: its words in order, then an object of its inputs, then its flags, such as `env.timer.add(t, "remind", { words: "Stand-up" })`. A verb of two words is in camelCase, such as `env.screen.recordStop()`. |
| `env.notify(words, flags)`        | `openspot notify`, such as `env.notify("Uploading 3 files.", { id: "upload" })`. It also takes an array of blocks, which draws a frame. |
| `env.<binding>.<action>(inputs)`  | An action of a spot you bind. It gives back its `out=` block as an object, or `null` when people close it. |
| `env.emit(event, values)`         | `openspot emit`: sends one of your spot's events.                             |
| `env.fetch(url, options)`         | The web, as a browser's `fetch`; see [Fetch from the web](../connect/the-web.md). |
| `env.cache.get(name)`, `env.cache.set(name, value)` | Your spot's cache, at once and with no `await`; see [Keep a copy that goes old](../remember/cache.md). |
| `env.open(id)`                    | `openspot spot open`: opens the panel on a spot.                              |
| `env.words(id, words, detail, { parent, class })`, `env.group(id, title, parent)`, `env.item(block, press)` | The blocks of words over a detail, of a group of a list, and of an item with its `button=press`, as [the shell helper](../reference/protocol.md#the-shell-helper) prints them; spread them into your answer. |
| `env.locale`, `env.currency`      | The language and region of the Mac, such as `en-US`, and its currency, such as `USD`. |
| `env.settings`                    | Your spot's settings, by name.                                                |

## Check it in your editor

To have your editor check each function, write the types beside `tip.js`:

```sh
openspot types tip
```

This writes `openspot.d.ts`. Then put `/** @satisfies {import("./openspot").Handlers} */` before `export default`.

## Know what it can't do

A JavaScript spot is one file. It can't `import`, read files or start a program, except through an `openspot` command.
It reaches the network only with `env.fetch`.

A call has the time of any run, its `await`s included; see [How a run ends](../reference/protocol.md#how-a-run-ends).
Of that, the code itself runs for 10 seconds at most.

## See also

- [Build a compiled spot](swift.md) writes a spot in Swift or Rust.
- [Talk to other spots](../connect/other-spots.md) calls the actions of a spot you bind.
