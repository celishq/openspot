# Write it in JavaScript

You'll build Tip: type `tip 42` in the panel, and three totals show as you type, with a 15, 20 and 25% tip. Press one
to copy it.

## Make the folder

`tip.spot/spot.toml`:

```text
main = "tip.js"
title = "Tip"
icon = "percent"

[uses]
clipboard = "Copies the total you pick."

[on]
search = true
```

`tip.spot/tip.js`:

```text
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

Don't make `tip.js` executable. Type `tip 42` in the panel, and the rows 48.30, 50.40 and 52.50 show in the same
keystroke.

## How it works

Openspot runs a `.js` spot inside the app, so it answers at once, and asks it at each key. Each handler is a function of the object that
`export default` gives, and what it returns is its answer. `search` answers the panel's search, and `press` a press, as
`tip.sh search` and `tip.sh press` would. `search` is a read, so it changes nothing. `press` is an act, so it may
change the Mac, such as the clipboard.

Each function gets two things. The first is the inputs, by name. An input your spot declares comes by its name, and an
input Openspot adds has `openspot.` before it: `input["openspot.query"]` here, `input["openspot.item"]` in `press`. `search` returns
nothing for a text that isn't a tip, so Tip answers only `tip <amount>`. A number, a `bool` or a list in your
`spot.toml` comes as a number, a boolean or an array. A key of your own on the pressed row, such as `data.path=`, comes
as `input["openspot.item.data.path"]`.

The second, `env`, calls Openspot's actions, which are its commands. `env.notify("Copied")` runs the `notify` command,
which also takes the array of blocks that a handler returns, and `env.timer.add(time, "remind")` is `openspot timer add <time> remind`. Each one waits, gives back what the command
printed, and throws when the command fails. A command needs its use in `[uses]`, as in a script.

`openspot.call(words, stdin)` runs a command too, but it answers before the function goes on, with
`{ stdout, stderr, code }`. Use it when you need the answer in the same keystroke, or when the command reads stdin, as
`clipboard copy` does.

`openspot.blocks(text)` reads what a command printed as one object for each block, with each value as it was before
the command wrote it, and a key that repeats, such as `file`, as a list. So
`openspot.blocks(openspot.call(["timer", "list"]).stdout)` gives each timer as `{ item, title, at, ... }`.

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
| `env.<noun>.<verb>(...)`          | An `openspot` command: its words in order, then an object of its inputs, then its options, such as `env.timer.add(t, "remind", { words: "Stand-up" })`. |
| `env.<binding>.<action>(inputs)`  | An action of a spot you bind. It gives back its `out=` block as an object, or `null` when people close it. |
| `env.emit(event, values)`         | `openspot emit`: sends one of your spot's events.                            |
| `env.fetch(url, options)`          | The web, as a browser's `fetch`; see [Fetch from the web](../connect/the-web.md). |
| `env.cache.get(name)`, `env.cache.set(name, value)` | Your spot's cache, at once and with no `await`; see [Keep a copy that goes old](../remember/cache.md). |
| `env.open(id)`                    | `openspot spot open`: opens the panel on a spot.                             |
| `env.locale`, `env.currency`      | The language and region of the Mac, such as `en-US`, and the code of its currency, such as `USD`. |
| `env.settings`                    | Your spot's settings, by name.                                                |

A verb of two words is in camelCase, such as `env.screen.recordStop()` for `openspot screen record stop`.

## What it can't do

A JavaScript spot is one file. It can't `import`, read files or start a program, except through an `openspot`
command, and it reaches the network only with `env.fetch`. By default, `show` gets 10 seconds of running code, and every other handler 60 seconds. Time spent in an `await` doesn't count.

## Let your editor check it

```text
openspot types tip
```

This writes `openspot.d.ts` beside `tip.js`, with a type for each input, setting and command your spot can use. Put
`/** @satisfies {import("./openspot").Handlers} */` before `export default`, and your editor checks each function.

## Next

- [Build a compiled spot](swift.md)
- [Use another spot](../connect/other-spots.md)
