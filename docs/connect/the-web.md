# Fetch from the web

A spot can fetch from the web, such as a forecast or exchange rates, once it names each site it reaches. A spot in
JavaScript fetches with `env.fetch`, and a shell spot with `curl`.

Joke answers `joke` in the panel's search with a joke from the web.

`joke.spot/spot.toml`:

```toml
main = "joke.js"
title = "Joke"
icon = "face.smiling"

[uses.network]
"official-joke-api.appspot.com" = "Fetches a joke when you type joke."

[on]
search = true
```

`joke.spot/joke.js`:

```js norun
export default {
  async search(input, env) {
    if (input["openspot.query"] !== "joke") return
    const answer = await env.fetch("https://official-joke-api.appspot.com/random_joke")
    if (!answer.ok) return [{ item: "joke", title: "No joke today" }]
    const joke = await answer.json()
    return [{ item: "joke", title: joke.setup, detail: joke.punchline }]
  },
}
```

People see each site and its reason when they add your spot, and Openspot refuses every other site. When you can't know the
sites ahead, such as for a link that people paste, name the whole web instead:

```toml
[uses]
network = "Reads the title of a link you paste."
```

[`[uses.network]`](../reference/spot-toml.md#usesnetwork) also says how a request can prove who the person is.

## Handle a failed fetch

When the web answers with an error, Joke shows No joke today. When no answer comes, such as while the Mac is offline, the
promise rejects with an error whose `cause` says why, such as `offline`. Show each as an item of your own.
[env.fetch](../reference/javascript-api.md#envfetch) lists each cause and limit.

## Keep the search quick

A fetch lands well after the key, so a search that fetches at each key feels slow. Joke fetches only when the query is
exactly `joke`. Keep what you fetch in [a cache](../remember/cache.md), and fetch it in the cache's filler.

## See also

- [Use the Mac](the-mac.md) lists the other uses a spot can name.
- [Take text from anywhere](channels.md) brings a server's news to your spot with no fetch.
