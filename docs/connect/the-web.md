# Fetch from the web

Joke answers `joke` in the panel's search with a joke from the web.

A spot can fetch from the web once it names `network` in `[uses]`. A spot in JavaScript fetches with `env.fetch`. A
shell spot uses `curl`, and a [compiled spot](../further/swift.md) its language's own client, such as `URLSession`.
Without `network`, each of them fails to reach the web.

## Fetch in JavaScript

Use `env.fetch` in a JavaScript spot. Joke's `joke.spot/spot.toml` names the use, with a reason people see:

```toml
main = "joke.js"
title = "Joke"
icon = "face.smiling"

[uses]
network = "Fetches a joke from the web."

[on]
search = true
```

`joke.js` fetches the joke when the query is `joke`:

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

When you type `joke`, the item shows a joke once the web answers.

`env.fetch` works as a browser's `fetch`. [env.fetch](../reference/javascript-api.md#envfetch) lists what it takes and
what its answer holds.

## Handle a failed fetch

When the web answers with an error, Joke shows No joke today. But a fetch can also fail before any answer comes, such as
when the Mac is offline. Then the promise rejects with an error whose `cause` says why, such as `offline`.
[env.fetch](../reference/javascript-api.md#envfetch) lists each cause and limit. Show each as an item of your own, such
as No exchange rates when the Mac is offline.

## Keep the search quick

Joke fetches only when the query is exactly `joke`, and for good reason: a fetch lands well after the key, so a search
that fetches at each key feels slow. Keep what you fetch in [a cache](../remember/cache.md), and fetch it in the cache's filler.

## See also

- [Keep a copy that goes old](../remember/cache.md) keeps what you fetch.
- [Use the Mac](the-mac.md) lists the other uses a spot can name.
