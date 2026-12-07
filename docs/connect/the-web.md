# Fetch from the web

A spot can fetch from the web once it names `network` in `[uses]`.

A spot in JavaScript fetches with `env.fetch`. A shell spot uses `curl`, and a [compiled spot](../further/swift.md) its
language's own client, such as `URLSession`. Without `network`, each of them fails to reach the web.

## Fetch in JavaScript

Use `env.fetch` in a JavaScript spot. Joke answers `joke` in the panel's search with a joke from the web. Its
`joke.spot/spot.toml` names the use, with a reason people see:

```text
main = "joke.js"
title = "Joke"
icon = "face.smiling"

[uses]
network = "Fetches a joke from the web."

[on]
search = true
```

`joke.js` fetches the joke when the query is `joke`:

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

When you type `joke`, the item shows a joke once the web answers.

`env.fetch(url, { method, headers, body })` takes `http` and `https` addresses and the options of a browser's `fetch`.
Its answer has `ok`, `status`, `url`, `headers.get(name)`, `text()` and `json()`.

## Handle a failed fetch

An answer holds 32 MB at most and arrives within 30 seconds. Otherwise the promise rejects with an error whose `cause`
says why:

- `offline`: the Mac has no network.
- `timeout`: no answer came in time.
- `limit`: the answer was too large.
- `refused`: the spot has no `network` in `[uses]`.
- `unavailable`: the address can't be reached, or isn't `http` or `https`.

Show each as an item of your own, such as No exchange rates when the Mac is offline.

## Keep the search quick

A fetch lands after the key, so a search that fetches at each key feels slow. Keep what you fetch in
[a cache](../remember/cache.md), and fetch it in the cache's filler.

## See also

- [Keep a copy that goes old](../remember/cache.md) keeps what you fetch.
- [Use the Mac](the-mac.md) lists the other uses a spot can name.
