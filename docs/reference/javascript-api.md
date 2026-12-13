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
    const copied = openspot.call(["clipboard", "copy"], input["openspot.item"])
    if (copied.code !== 0) throw new Error("Can't copy the total.")
    await env.notify(`Copied ${input["openspot.item"]}.`)
  },
}
```

The API has these parts:

| Part                            | Holds                                           |
| ------------------------------- | ----------------------------------------------- |
| [The file](#the-file)           | How Openspot loads it and calls each word.      |
| [Inputs](#inputs)               | How each input and setting arrives.             |
| [Return values](#return-values) | What each kind of answer shows.                 |
| [env](#env)                     | The commands, the web, the cache and the Mac.   |
| [openspot](#openspot)           | The calls that answer at once.                  |
| [Limits](#limits)               | What it can't do, and how long it runs.         |

<details>
<summary><b>The file</b> — The file that <code>main</code> names, and the object it exports.</summary>

## The file

`main` names the file, such as `"tip.js"`. Its `export default` gives an object, and each word is a function of it,
such as `search`, `press` or the id of an action. Openspot calls it with `(input, env)`.

- Don't make the file executable. An executable `.js` file runs as a program, as a script does.
- It can't [stay](spot-toml.md#stay).

</details>

<details>
<summary><b>Inputs</b> — How a function reads its inputs and settings.</summary>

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

</details>

<details>
<summary><b>Return values</b> — What a function returns decides what Openspot shows.</summary>

## Return values

What a function returns decides what Openspot shows:

| It returns              | Openspot shows                                                       |
| ----------------------- | -------------------------------------------------------------------- |
| An array of objects     | One block for each object, with its keys as lines, such as `item`.  |
| A string                | The lines in it, as a script prints them.                            |
| Another object          | The action's outputs, as an `out=` block: each key is one output.    |
| Nothing                 | Nothing. The panel closes after a press.                             |

- A function can also return a promise of any of these.
- An array as a value of a key repeats the key, once per value.
- When a function throws, the call fails with its message, as a script that prints `error=` does.

</details>

<details>
<summary><code>env</code> — The methods of the second argument of each function.</summary>

## env

`env` is the second argument of each function. Each method that runs a command waits, gives back what the command
printed, and throws when the command fails. A command needs its [use](spot-toml.md#uses), as in a script.

| Method | What it does |
| ------ | ------------ |
| <a id="envnounverb"></a>`env.<noun>.<verb>()` | An `openspot` command: its words in order, then an object of its inputs, then its flags, such as `env.timer.add(t, "remind", { words: "Stand-up" })`. |
| <a id="envnotify"></a>`env.notify()` | `openspot notify`, such as `env.notify("Uploading 3 files.", { id: "upload" })`. An array of blocks in place of the words draws a frame. |
| <a id="envbindingaction"></a>`env.<binding>.<action>()` | An action of a spot you [bind](spot-toml.md#bindings), with an object of its inputs. It gives back its `out=` block as an object, or `null` when people close what it shows. |
| <a id="envemit"></a>`env.emit()` | `openspot emit`: sends one of your spot's [events](spot-toml.md#eventsname), such as `env.emit("streak", { days: 3 })`. |
| <a id="envfetch"></a>`env.fetch` | The web, as a browser's `fetch`: `env.fetch(url, { method, headers, body })`. It needs `network` in [`[uses]`](spot-toml.md#uses). |
| <a id="envcache"></a>`env.cache` | `env.cache.get(name)` and `env.cache.set(name, value)` read and write your spot's [cache](../remember/cache.md), at once and with no `await`. `get` returns `{ value, age }`, with the age in seconds, or `null`. |
| <a id="envopen"></a>`env.open()` | `openspot spot open`: opens the panel on a spot, by its id. |
| <a id="envwords-envgroup-envitem"></a>`env.words()`, `env.group()`, `env.item()` | The blocks that [the shell helper](protocol.md#the-shell-helper) prints, as an array to spread into your answer. |
| <a id="envlocale-envcurrency"></a>`env.locale`, `env.currency` | The language and region of the Mac, such as `en-US`, and its currency, such as `USD`. |
| <a id="envsettings"></a>`env.settings` | Your spot's settings, by name; see [Inputs](#inputs). |

#### `env.<noun>.<verb>()`: verbs, commands of one word, stdin and bytes

- A verb of two words is in camelCase, such as `env.screen.recordStop()`.
- A command of one word is a method of `env`, such as `env.notify()`.
- `stdin` in the object gives the command its stdin, a string or a `Uint8Array`, as
  [`openspot.call()`](#openspotcall) does. `bytes: true` gives back what it printed as a `Uint8Array`:

```js norun
const picture = await env.screen.shot("area", "-", { bytes: true })
await env.clipboard.copy(undefined, { stdin: picture })
```

#### `env.<binding>.<action>()`: streams of bytes

- A `Uint8Array` as the value of its [`pipe` input](spot-toml.md#inputsname) is the stream of that input.
- `{ bytes: true }` after the inputs gives back its [`pipe` output](spot-toml.md#outputsname) as a `Uint8Array`, such as
  `await env.optimizer.optimize({ picture }, { bytes: true })`.

#### `env.fetch`: its answer, its limits and why it fails

- It takes `http` and `https` addresses.
- Its answer has `ok`, `status`, `url`, `headers.get(name)`, `text()` and `json()`.
- An answer holds 32 MB at most and arrives within 30 seconds.

Otherwise the promise rejects with an error whose `cause` says why:

| `cause`       | Why                                                        |
| ------------- | ---------------------------------------------------------- |
| `offline`     | The Mac has no network.                                    |
| `timeout`     | No answer came in time.                                    |
| `limit`       | The answer was too large.                                  |
| `refused`     | The spot has no `network` in `[uses]`.                     |
| `unavailable` | The address can't be reached, or isn't `http` or `https`.  |

#### `env.words()`, `env.group()` and `env.item()`: their arguments

- `env.words(id, words, detail, { parent, class })` gives the words over a detail.
- `env.group(id, title, parent)` gives a group of a list.
- `env.item(block, press)` gives an item with its `button=press`.

</details>

<details>
<summary><code>openspot</code> — The global of the file.</summary>

## openspot

`openspot` is a global of the file.

| Call | What it does |
| ---- | ------------ |
| <a id="openspotcall"></a>`openspot.call()` | `openspot.call(words, stdin)` runs a command at once and gives back `{ stdout, stderr, code }`. Use it also for a command that reads stdin, such as `clipboard copy`. |
| <a id="openspotblocks"></a>`openspot.blocks()` | `openspot.blocks(text)` reads what a command printed as one object per block. Each value is unescaped, and a repeated key, such as `file`, becomes a list. |

#### `openspot.call()`: stdin and bytes

`stdin` is a string or a `Uint8Array`, and a command gets the bytes of a `Uint8Array` unchanged. `stdout` is a string.
To get it as a `Uint8Array`, such as the bytes of a picture, pass `{ bytes: true }` after `stdin`:

```js norun
const picture = openspot.call(["screen", "shot", "area", "-"], null, { bytes: true }).stdout
openspot.call(["clipboard", "copy"], picture)
```

</details>

<details>
<summary><b>Limits</b> — What a JavaScript spot can't do, and how long a call runs.</summary>

## Limits

- A JavaScript spot is one file. It can't `import`, read files or start a program, except through an `openspot`
  command.
- It reaches the network only with [`env.fetch`](#envfetch).
- A call has the time of any run, its `await`s included; see [How a run ends](protocol.md#how-a-run-ends). Of that, the
  code itself runs for 10 seconds at most.
- A call that waits on a promise that no command or fetch will settle fails after 30 seconds.

</details>
