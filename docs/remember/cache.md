# Keep a copy that goes old

Some values take a while to get but don't change often, such as a page from the web. A cache keeps a copy, so your spot
answers at once, and gets a fresh copy in the background once the old one is too old.

The examples on this page come from Quote, a spot that answers `quote` in the panel's search with a line it gets once a
day. Each section shows only the lines it adds, and [the whole spot](#the-whole-spot) is at the end.

![Quote's item in the panel's search, with the line it keeps for a day.](../images/keep-a-copy.png)

## Read a cache

Use a cache for a value that takes a while to get and that you can fetch again, such as a page from the web. Quote's
`search` reads its line from its cache:

```js part
search(input, env) {
  if (input["openspot.query"] !== "quote") return
  const line = env.cache.get("line")
  return { item: "quote", title: line ? line.value : "Getting a quote" }
},
```

`env.cache.get(name)` answers at once; see [env.cache](../reference/javascript-api.md#envcache). The first time
people type `quote`, the cache is empty, so the item shows Getting a quote. The line replaces it as soon as it
arrives.

## Fill it when it gets old

Quote's `search` only reads the line, so something else has to get it: the filler. In `spot.toml`, `[on]` holds
`"openspot.cache.line" = "1d"`, which names the filler of `line`, and the age after which it's old;
[`[on]`](../reference/spot-toml.md#on) says how to write an age. When a read finds `line` missing or old, Openspot runs
`openspot.cache.line`; [cache get](../reference/commands-keep.md#cache-get) says when a filler runs.

## Keep a new value

The filler ends by keeping what it got, with `env.cache.set(name, value)`:

```js part
"openspot.cache.line"(_, env) {
  env.cache.set("line", "Simple is better than complex.")
},
```

When the value changed, Openspot runs your search again; see [cache set](../reference/commands-keep.md#cache-set). So
set it in a filler, never in `search`, or `search` asks itself again and again.

## Use a cache from a script

In a language other than JavaScript, use the `openspot cache` commands. `set` takes the value on stdin:

```sh
openspot cache get line
openspot cache age line
```

[What your spot keeps](../reference/commands-keep.md) lists each command.

## Know what lasts

A cache is a copy, which Openspot or macOS may drop; [cache set](../reference/commands-keep.md#cache-set) says where it
lives and how much it holds. Keep what must last in [your data folder](data.md).

## The whole spot

<details>
<summary>Quote</summary>

`quote.spot/spot.toml`:

```toml
main = "quote.js"
title = "Quote"
icon = "quote.bubble"

[on]
search = true
"openspot.cache.line" = "1d"
```

`quote.spot/quote.js`:

```js
export default {
  search(input, env) {
    if (input["openspot.query"] !== "quote") return
    const line = env.cache.get("line")
    return { item: "quote", title: line ? line.value : "Getting a quote" }
  },
  "openspot.cache.line"(_, env) {
    env.cache.set("line", "Simple is better than complex.")
  },
}
```

</details>

## See also

- [Keep your own data](data.md) keeps what must last.
- [Write it in JavaScript](../further/javascript.md) lists what `env` holds.
- [Fetch from the web](../connect/the-web.md) gets a value to keep.
