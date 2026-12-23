# Keep a copy that goes old

Some values take a while to get but don't change often, such as a page from the web. A cache keeps a copy, so your spot
answers at once, and gets a fresh copy in the background once the old one is too old.

Quote answers `quote` in the panel's search with a line it gets once a day.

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
  async search(input, env) {
    if (input["openspot.query"] !== "quote") return
    const line = await env.cache.get("line")
    return { item: "quote", title: line ? line.value : "Getting a quote" }
  },
  async "openspot.cache.line"(_, env) {
    await env.cache.set("line", "Simple is better than complex.")
  },
}
```

![Quote's item in the panel's search, with the line it keeps for a day.](../images/keep-a-copy.png)

`"openspot.cache.line" = "1d"` names the filler of `line` and the age after which it's old. When a read finds `line` missing
or old, Openspot runs the filler, and when the value changes, it runs your search again. So the first time, the item
shows Getting a quote until the line arrives.

Set a cache in its filler, never in `search`, or `search` asks itself again and again.

## Use a cache from a script

In a language other than JavaScript, use the `openspot cache` commands:

```sh
openspot cache get line
openspot cache age line
```

[cache get](../reference/commands-keep.md#cache-get) says when a filler runs, and
[cache set](../reference/commands-keep.md#cache-set), which takes the value on stdin, how much a cache holds.

## Know what lasts

Openspot or macOS may drop a cache. Keep what must last in [your data folder](data.md).

## See also

- [Write it in JavaScript](../further/javascript.md) shows a spot that runs inside Openspot.
- [Fetch from the web](../connect/the-web.md) gets a value to keep.
