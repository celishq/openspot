# Write it in JavaScript

Most spots are scripts that Openspot starts for each answer. A spot in JavaScript is one file that runs inside Openspot
instead, so it answers in the same keystroke. It fits a spot that answers each key, such as a calculator in search. A
script that starts a program or reads files is better in shell.

The examples on this page come from Tip, a spot that shows three totals as you type `tip 42` and copies the one you
press.

## Answer each word with a function

Tip answers two words: `search` as you type, and `press` when you pick a total. A `.js` spot is an object that
`export default` gives. Each word is a function of it, and its return value is the answer. Name the file in `spot.toml`:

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
  async press(input, env) {
    await env.clipboard.copy(undefined, { stdin: input["openspot.item"] })
  },
}
```

When you type `tip 42`, the items 48.30, 50.40 and 52.50 show in the same keystroke.

A function gets the inputs by name, such as `input["openspot.query"]`. `search` returns an array, so each object is an
item. [Inputs](../reference/javascript-api.md#inputs) says how each type arrives, and
[Return values](../reference/javascript-api.md#return-values) what each answer shows.

## Put blocks inside blocks

To lay out a sheet, give a block the blocks inside it as `children`. Each child sits in that block, so you don't write
its `parent`. Ports lists two ports, and the first one names its Return Open in the footer:

```toml
main = "ports.js"
title = "Ports"
icon = "network"
```

`ports.js`:

```js
export default {
  show() {
    return [
      { frame: "", title: "Ports" },
      { box: "list", role: "list", children: [
        { item: "4120", title: ":3000", detail: "node", children: [{ button: "press", title: "Open" }] },
        { item: "5432", title: ":5432", detail: "postgres" },
      ] },
    ]
  },
}
```

[Blocks](../reference/blocks.md) lists each kind of block and its keys.

## Run an openspot command

To act on the Mac, such as to copy, notify or fetch, a function calls Openspot. A function gets `env` as its second
argument, and each `openspot` command is a method of it:

```js norun
async press(input, env) {
  await env.notify("Uploading 3 files.", { id: "upload" })
}
```

Each call waits, and throws when the command fails. [env](../reference/javascript-api.md#env) lists each member, such
as `env.fetch` and `env.settings`.

## Check it in your editor

To have your editor check each function before Openspot runs the file, write the types beside `tip.js`:

```sh
openspot types tip
```

This writes `openspot.d.ts`. Then put `/** @satisfies {import("./openspot").Handlers} */` before `export default`.

## Know what it can't do

Since it runs inside Openspot, a spot in JavaScript reaches files, programs and the web only through `env`.
[Limits](../reference/javascript-api.md#limits) lists what it can't do, and how long a call may run.

## See also

- [Build a compiled spot](swift.md) writes a spot in Swift or Rust.
- [Talk to other spots](../connect/other-spots.md) calls the actions of a spot you bind.
