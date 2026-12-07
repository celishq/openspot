# Keep a copy that goes old

A cache keeps a copy of a value your spot fetches, such as a quote, and Openspot fills it again when it gets old.

## Read a cache

Use a cache for a value that takes a while to get and that you can fetch again, such as a page from the web. Quote
answers `quote` in the panel's search with a line it keeps for a day. It reads the line from its cache, and names a
filler for it in `[on]`:

```toml
main = "quote.js"
title = "Quote"
icon = "quote.bubble"

[on]
search = true
"openspot.cache.line" = "1d"
```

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
![Quote's item in the panel's search, with the line it keeps for a day.](../images/keep-a-copy.png)

`env.cache.get(name)` answers at once, with `{ value, age }` and the age in seconds, or with `null`. The first time
people type `quote`, the cache is empty, so the item shows Getting a quote. The line replaces it once the filler has
kept it.

## Fill it when it gets old

`"openspot.cache.line" = "1d"` names the filler of `line`, and the age after which it's old. An age takes `s`, `m`, `h`
or `d`. When a read finds `line` missing or old, Openspot runs `openspot.cache.line` in the background, one run at a
time.

Nothing runs on a clock, so a cache that no one reads never fills. [`[on]`](../reference/spot-toml.md#on) lists every
key.

## Keep a new value

`env.cache.set(name, value)` keeps the value. When the value changed, Openspot runs your search again and shows your
open sheet again. So set a cache only in its filler. A set in `search` makes `search` run again and again.

## Use a cache from a script

In a language other than JavaScript, use the `openspot cache` commands. `set` takes the value on stdin:

```sh
openspot cache get line
openspot cache age line
```

[What your spot keeps](../reference/commands.md#what-your-spot-keeps) lists each command.

## Know what lasts

A cache lives in Openspot's caches folder, with 16 MB for each spot by default. It lasts through a restart, but it's a
copy. Openspot may drop it from memory when your Mac runs low, and macOS may clear the folder. Keep what must last in
[your data folder](data.md).

## See also

- [Keep your own data](data.md) keeps what must last.
- [Write it in JavaScript](../further/javascript.md) lists what `env` holds.
- [Fetch from the web](../connect/the-web.md) gets a value to keep.
