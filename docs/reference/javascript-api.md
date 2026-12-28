# JavaScript

A JavaScript spot is one `.js` file that runs inside Openspot. [Write it in JavaScript](../further/javascript.md)
builds one.

A spot in JavaScript that uses most of the API looks like this:

```js norun
export default {
  search(input) {
    const query = input["openspot.query"]
    if (!query.startsWith("tip ")) return
    return [{ item: "42", title: "48.30", detail: "42 with a 15% tip" }]
  },
  async press(input, env) {
    await env.clipboard.copy(undefined, { stdin: input["openspot.item"] })
    await env.notify(`Copied ${input["openspot.item"]}.`)
  },
}
```

## The file

`main` names the file, such as `"tip.js"`. Its `export default` gives an object, and each word is a function of it,
such as `search`, `press` or the id of an action. Openspot calls it with `(input, env)`.

- Don't make the file executable. An executable `.js` file runs as a program, as a script does.
- It can't [stay](spot-toml.md#stay).

## Inputs

`input` holds each input by name, such as `input["openspot.query"]`, and `env.settings` each setting. A value arrives
by its [type](spot-toml.md#types):

| Type                   | Arrives as                                   |
| ---------------------- | -------------------------------------------- |
| `number`, `duration`   | A number.                                    |
| `bool`                 | A boolean, `true` only for the text `true`.  |
| A list, such as `[file]` | An array. A required list with no value is `[]`. |
| Any other type         | A string.                                    |
| An input it doesn't declare | A string, or an array of strings when it comes more than once. |

## Return values

What a function returns decides what Openspot shows:

| It returns              | Openspot shows                                                       |
| ----------------------- | -------------------------------------------------------------------- |
| An array of objects     | One block for each object, with its keys as lines, such as `item`.  |
| A string                | The lines in it, as a script prints them.                            |
| Another object          | The action's outputs, as an `out=` block: each key is one output.    |
| `true`                  | The line `true`.                                                     |
| Nothing, or `false`     | Nothing.                                                             |

- A function can also return a promise of any of these. An array as a value of a key repeats the key, once per value.
- `children` holds the blocks inside a block, such as `{ box: "row", children: [{ text: "left", value: "Left" }] }`.
  Each child gets the block's id as its `parent`, so it can't name one of its own. A block with
  `parent` works too.
- When a function throws, the call fails with its message, as a script that prints `error=` does.

## env

`env` is the second argument of each function. Each method that runs a command waits, gives back what the command
printed, and throws when the command fails, with its exit code as the `cause` of the error. A command needs its [use](spot-toml.md#uses), as in a script.

| Method | What it does |
| ------ | ------------ |
| <a id="envnounverb"></a>`env.<noun>.<verb>()` | An `openspot` command: its words in order, then an object of its inputs, then its flags, such as `env.timer.add(t, "remind", { words: "Stand-up" })`. |
| <a id="envnotify"></a>`env.notify()` | `openspot notify`, such as `env.notify("Uploading 3 files.", { id: "upload" })`. An array of blocks in place of the words draws a frame. |
| <a id="envbindingaction"></a>`env.<binding>.<action>()` | An action of a spot you [bind](spot-toml.md#bindings), with an object of its inputs. It gives back its `out=` block as an object, or `null` when people close what it shows. |
| <a id="envemit"></a>`env.emit()` | `openspot emit`: sends one of your spot's [events](spot-toml.md#eventsname), such as `env.emit("streak", { days: 3 })`. |
| <a id="envfetch"></a>`env.fetch` | The web, as a browser's `fetch`: `env.fetch(url, { method, headers, body, authorize })`. It needs `network` in [`[uses]`](spot-toml.md#uses). `authorize: true` signs the request as the person, to a host of [`[uses.network]`](spot-toml.md#usesnetwork). |
| <a id="envcache"></a>`env.cache` | `await env.cache.get(name)` and `await env.cache.set(name, value)` read and write your spot's [cache](../remember/cache.md), in the same turn of the key. `get` gives `{ value, age }`, with the age in seconds, or `null`. `set` keeps the value as a string, and rejects with an error that says why it can't. |
| <a id="envopen"></a>`env.open()` | Opens a file, an app or a link, as [`open`](commands-keep.md#open) does, such as `env.open(path, { reveal: true })`. Start a file of the data folder with `./`. With the id of a spot, it opens the panel on that spot. |
| <a id="envwords-envgroup-envitem"></a>`env.words()`, `env.group()`, `env.item()` | The blocks that [the shell helper](protocol.md#the-shell-helper) prints, as an array to spread into your answer. |
| <a id="envlocale-envcurrency"></a>`env.locale`, `env.currency` | The language and region of the Mac, such as `en-US`, and its currency, such as `USD`. |
| <a id="envsettings"></a>`env.settings` | Your spot's settings, by name; see [Inputs](#inputs). |

#### `env.<noun>.<verb>()`: verbs, commands of one word, stdin and bytes

- A verb of two words is in camelCase, such as `env.screen.recordStop()`.
- A command of one word is a method of `env`, such as `env.notify()`.
- `stdin` in the object gives the command its stdin, a string or a `Uint8Array`, whose bytes it gets unchanged.
  `bytes: true` gives back what it printed as a `Uint8Array`:

```js norun
const picture = await env.screen.shot("area", "-", { bytes: true })
await env.clipboard.copy(undefined, { stdin: picture })
```

#### `env.<binding>.<action>()`: streams of bytes

- A `Uint8Array` as the value of its [`pipe` input](spot-toml.md#inputsname) is the stream of that input.
- `{ bytes: true }` after the inputs gives back its [`pipe` output](spot-toml.md#outputsname) as a `Uint8Array`, such as
  `await env.optimizer.optimize({ picture }, { bytes: true })`.

#### `env.fetch`: its answer, its limits and why it fails

- It takes `http` and `https` addresses, and has [limits](#limits).
- Its answer has `ok`, `status`, `url`, `headers.get(name)`, `text()` and `json()`.
- `authorize: true` adds an `Authorization` header in place of one the spot set:

```js norun
const answer = await env.fetch("https://usage.example.com/sql", { method: "POST", body: sql, authorize: true })
```

When it gets no answer, the promise rejects with an error whose `cause` says why:

| `cause`       | Why                                                        |
| ------------- | ---------------------------------------------------------- |
| `offline`     | The Mac has no network.                                    |
| `timeout`     | No answer came in time.                                    |
| `limit`       | The answer was too large.                                  |
| `refused`     | The spot has no `network` in `[uses]`, `env.fetch` names a site that its `[uses.network]` doesn't list, or `authorize: true` names an `http` link or a site without `authorize = true`. |
| `no-account`  | `authorize: true`, and the Mac has no account.             |
| `unavailable` | The address can't be reached, or isn't `http` or `https`.  |

#### `env.words()`, `env.group()` and `env.item()`: their arguments

- `env.words(id, words, detail, { parent, class })` gives the words over a detail.
- `env.group(id, title, parent)` gives a group of a list.
- `env.item(block, press)` gives an item with its `button=press`.

## openspot

`openspot` is a global of the file.

| Call | What it does |
| ---- | ------------ |
| <a id="openspotblocks"></a>`openspot.blocks()` | `openspot.blocks(text)` reads what a command printed as one object per block. Each value is unescaped, and a repeated key, such as `file`, becomes a list. |
| <a id="openspotgaps"></a>`openspot.gaps()` | `openspot.gaps(text)` finds the gaps of a text, such as `{query}`, each name once whatever its case. `names` lists them all, and `asked` leaves out `date` and `clipboard`, which need no answer. `fill(write)` gives the text with each gap replaced by what `write(name, before)` returns, where `name` is in lowercase and `before` is the text in front of the gap. |
| <a id="openspotinturn"></a>`openspot.inTurn()` | `openspot.inTurn(change)` runs an async function once each earlier one of your spot is done, and gives what it returns. Read, change and keep in one of them, so two quick presses lose nothing. One that fails doesn't stop the next. A change inside another change waits forever, so don't nest them. |

## Limits

- A JavaScript spot is one file. It can't `import`, read files or start a program, except through an `openspot`
  command, and it reaches the network only with [`env.fetch`](#envfetch).

| What                                                        | Limit                                                    |
| ----------------------------------------------------------- | -------------------------------------------------------- |
| A call, its `await`s included                               | The time of [any run](protocol.md#how-a-run-ends).       |
| The code itself, of that                                    | 10 seconds.                                              |
| A wait on a promise that no command or fetch will settle    | 30 seconds, or the [`timeout`](spot-toml.md#timeout) of the action. |
| An answer of `env.fetch`                                    | 32 MB and 30 seconds.                                    |

- A call that reaches its limit, or that people stop, ends the commands it waits for and can't run another.
- With `timeout`, a later call can settle the promise:

```js norun
let opened
export default {
  async knock() { return new Promise((resolve) => { opened = resolve }) },
  async open(input) { opened({ who: input.who }) },
}
```

- Calls of your spot share the file's top-level values until no call has come for 30 seconds, or for one and a half times
  `every` when that is longer. A call that runs too long clears them too. Keep what must last in [`env.cache`](#envcache).
- A thrown error with a `code` from 2 to 125 ends the call with that exit code, such as `4` for closed; see
  [How a command ends](commands.md#how-a-command-ends):

```js norun
throw Object.assign(new Error("You closed the alert."), { code: 4 })
```
