# Fetch from the web

You'll build Joke, which answers `joke` in the panel's search with a joke from the web.

## Make the spot

`joke.spot/spot.toml`:

```text
main = "joke.js"
title = "Joke"
icon = "face.smiling"

[uses]
network = "Fetches a joke from the web."

[on]
search = true
```

`joke.spot/joke.js`:

```text
export default {
  async search(input, env) {
    if (input["openspot.query"] !== "joke") return
    const answer = await env.fetch("https://official-joke-api.appspot.com/random_joke")
    if (!answer.ok) return { item: "joke", title: "No joke today" }
    const joke = await answer.json()
    return { item: "joke", title: joke.setup, detail: joke.punchline }
  },
}
```

Type `joke`. The item shows a joke once the web answers.

## How it works

`network` in `[uses]` tells people your spot reaches the web. Without it, a fetch fails with `refused`.

`env.fetch(url, { method, headers, body })` takes `http` and `https` addresses and the options of a browser's `fetch`.
Its answer has `ok`, `status`, `url`, `headers.get(name)`, `text()` and `json()`.

By default, an answer holds 32 MB at most and arrives within 30 seconds. Otherwise the promise rejects with an error
whose `cause` says why: `offline`, `timeout`, `limit`, `refused` or `unavailable`. Show each as an item of your own, such
as No exchange rates when the Mac is offline.

A fetch lands after the key, so a search that fetches on each key feels slow. Keep what you fetch in
[a cache](../remember/cache.md), and fetch it in the cache's filler.

A shell spot uses `curl`, and a [compiled spot](../further/swift.md) its language's own client, such as `URLSession`.

## Next

- [Keep a copy that goes old](../remember/cache.md)
- [Use the Mac](the-mac.md)
