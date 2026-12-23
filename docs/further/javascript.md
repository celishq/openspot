# Write it in JavaScript

A spot in JavaScript is one file that runs inside Openspot, so it answers in the same keystroke. It fits a spot that
answers each key, such as a calculator in the search. A spot that starts a program or reads files is better in shell.

Tip shows three totals as you type `tip 42`, and copies the one you press.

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
  async press(input, env) {
    await env.clipboard.copy(undefined, { stdin: input["openspot.item"] })
  },
}
```

Each word is a function of the object that `export default` gives. It gets the inputs by name, and its return value is the
answer: here, an array with one object for each block.
[Return values](../reference/javascript-api.md#return-values) lists the others.

`env` holds each `openspot` command as a method. A call waits, and throws when the command fails.
[env](../reference/javascript-api.md#env) lists the rest, such as `env.fetch` and `env.settings`.

## Put blocks inside blocks

To lay out a sheet, give a block the blocks inside it as `children`, so you don't write their `parent`:

```js norun
show() {
  return [
    { frame: "", title: "Ports" },
    { box: "list", role: "list", children: [
      { item: "4120", title: ":3000", detail: "node", children: [{ button: "press", title: "Open" }] },
      { item: "5432", title: ":5432", detail: "postgres" },
    ] },
  ]
},
```

## Check it in your editor

To have your editor check each function, write the types beside `tip.js`:

```sh
openspot types tip
```

This writes `openspot.d.ts`. Then put `/** @satisfies {import("./openspot").Handlers} */` before `export default`.

## Know what it can't do

A spot in JavaScript reaches files, programs and the web only through `env`.
[Limits](../reference/javascript-api.md#limits) lists what it can't do, and how long a call may run.

## See also

- [Answer as people type](../react/typing.md) shows the three ways into the search.
- [Run your spot on a server](server.md) runs the same file on a server.
