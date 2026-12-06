# Keep a copy that goes old

You'll build Quote, which answers `quote` in the panel's search with a line it keeps for a day.

## Make the spot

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
![Quote's item in the panel's search, with the line it keeps for a day.](../images/keep-a-copy.png)

Type `quote`. It shows Getting a quote, and the line replaces it as soon as it arrives.

## How it works

`env.cache.get(name)` returns `{ value, age }`, with the age in seconds, or `null`, at once.

`"openspot.cache.line" = "1d"` in `[on]` names the filler of `line`. When a read finds `line` missing or a day old,
Openspot runs `openspot.cache.line` in the background, one run at a time. An age takes `s`, `m`, `h` or `d`. Nothing
runs on a clock, so a cache that no one reads never fills.

`env.cache.set(name, value)` keeps the value. When it changed, Openspot runs your search again and shows your open sheet
again. So set it in a filler, never in `search`, or `search` asks itself again and again.

In another language, use `openspot cache get <name>`, `openspot cache age <name>` and `openspot cache set <name>`, which
takes the value on stdin.

## What lasts

A cache lives in Openspot's caches folder, with 16 MB for each spot by default. It lasts through a restart, but it's a
copy: Openspot may drop it from memory when your Mac runs low, and macOS may clear the folder. Keep what must last in
[your data folder](data.md).

## Next

- [Keep your own data](data.md)
- [Use the Mac](../connect/the-mac.md)
