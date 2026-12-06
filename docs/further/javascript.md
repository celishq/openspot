# Write it in JavaScript

You'll build Tip: type `tip 42` in the panel, and three totals show as you type, with a 15, 20 and 25% tip. Press one
to copy it.

## Make the folder

`tip.spot/spot.toml`:

```toml
main = "tip.js"
title = "Tip"
icon = "percent"

[uses]
clipboard = "Copies the total you pick."

[on]
search = true
```

`tip.spot/tip.js`:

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

Type `tip 42`, and the items 48.30, 50.40 and 52.50 show in the same keystroke. Don't make `tip.js` executable.

## How it works

Openspot runs a `.js` spot inside the app, so it answers at once, and Openspot asks it on each key. Each word is a
function of the object that `export default` gives, and its return value is its answer.

A function gets the inputs by name, such as `input["openspot.query"]`. A number, a `bool` or a list arrives as a
number, a boolean or an array.

The second argument, `env`, runs Openspot's commands. Each call waits, gives back what the command printed, and throws
when it fails. A command needs its use, as in a script.

`openspot.call(words, stdin)` runs a command and answers at once with `{ stdout, stderr, code }`. Use it for an answer
in the same keystroke, or for a command that reads stdin, such as `clipboard copy`.

`openspot.blocks(text)` reads what a command printed as one object per block. Each value is unescaped, and a repeated
key, such as `file`, becomes a list.

## What a function returns

| It returns              | Openspot shows                                                       |
| ----------------------- | -------------------------------------------------------------------- |
| An array of objects     | One block for each object, with its keys as lines, such as `item`.  |
| A string                | The lines in it, as a script prints them.                            |
| Another object          | The action's outputs, as an `out=` block: each key is one output.    |
| Nothing                 | Nothing. The panel closes after a press.                             |

A function that throws fails with its message, as a script that prints `error=` does.

## What `env` holds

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

## What it can't do

A JavaScript spot is one file. It can't `import`, read files or start a program, except through an `openspot` command.
It reaches the network only with `env.fetch`. By default, `show` gets 10 seconds of running code, and each other word
60 seconds. Time spent in an `await` doesn't count.

`openspot types tip` writes `openspot.d.ts` beside `tip.js`. Put `/** @satisfies {import("./openspot").Handlers} */`
before `export default`, and your editor checks each function.

## Next

- [Build a compiled spot](swift.md)
- [Use another spot](../connect/other-spots.md)
