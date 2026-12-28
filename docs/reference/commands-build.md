# Build and check

These commands build, run, check and draw a spot, and print the guide and prompts. [Build and check a spot](../build-and-check-a-spot.md) shows how they work together:

```sh
openspot spot new ports
openspot spot run ports show
openspot check spots
```

| Noun         | Does                                         |
| ------------ | -------------------------------------------- |
| `guide`      | Prints the guide to building a spot.         |
| `help`       | Prints the commands.                         |
| `version`    | Prints the version of Openspot.              |
| `batch`      | Runs one call for each line of stdin.        |
| `schema`     | Prints the JSON Schema of `spot.toml`.       |
| `types`      | Writes the types for a spot.                 |
| `spot`       | Makes, runs, tests and measures a spot.      |
| `check`      | Checks spots and sheets.                     |
| `render`     | Draws sheets, cards and windows to pictures. |
| `playground` | Opens the Playground.                        |
| `prompt`     | Prints prompts to build and change spots.    |

## What each command needs

| Command             | Use     | In a read | Who      |
| ------------------- | ------- | --------- | -------- |
| `guide`             | None    | Works     | Any spot |
| `help`              | None    | Works     | Any spot |
| `version`           | None    | Works     | Any spot |
| `batch`             | None    | Works     | Any spot |
| `schema`            | None    | Works     | Any spot |
| `schema words`      | None    | Works     | Any spot |
| `types`             | None    | Works     | Any spot |
| `spot new`          | `spots` | Works     | Any spot |
| `spot build`        | `spots` | Works     | Any spot |
| `spot test`         | `spots` | Works     | Any spot |
| `spot run`          | `spots` | Works     | Any spot |
| `spot actions`      | None    | Works     | Any spot |
| `spot log`          | `spots` | Works     | Any spot |
| `spot stats`        | None    | Works     | Any spot |
| `check spots`       | None    | Works     | Any spot |
| `check sheet`       | None    | Works     | Any spot |
| `check spot`        | None    | Works     | Any spot |
| `render sheet`      | None    | Works     | Any spot |
| `render card`       | None    | Works     | Any spot |
| `render spot`       | None    | Works     | Any spot |
| `render panel`      | None    | Works     | Any spot |
| `render float`      | None    | Works     | Any spot |
| `render settings`   | None    | Works     | Any spot |
| `render playground` | None    | Works     | Any spot |
| `render timeline`   | None    | Works     | Any spot |
| `render store`      | None    | Works     | Any spot |
| `playground open`   | None    | Fails     | Any spot |
| `prompt new`        | None    | Works     | Any spot |
| `prompt change`     | None    | Works     | Any spot |
| `prompt theme`      | None    | Works     | Any spot |

<details>
<summary><code>guide</code> — Prints the docs map, or one part.</summary>

## guide

`openspot guide [address | --all | --find <words>...]`

With no address, it prints the map, with the address and the size of each part.

- An address is a page, a page/section, or the name of a key, a block, a class or a command, which prints its row.
- `--find` lists each part that holds every word, and `--all` prints the whole guide.

</details>

<details>
<summary><code>help</code> — Prints the verbs, or those of a noun.</summary>

## help

`openspot help [noun [verb]] [--json]`

With no noun, it prints each noun under the page that holds its commands. A noun prints a line for each verb, and a verb
what it needs and its entry of these pages. `--json` prints each verb with its form, its gist, its page, its use, its
effect and whether it needs the app. `--help` after a noun or a verb does the same.

</details>

<details>
<summary><code>version</code> — Prints the version of Openspot.</summary>

## version

`openspot version`

`openspot --version` does the same.

</details>

<details>
<summary><code>batch</code> — Runs one call for each line of stdin.</summary>

## batch

`openspot batch`

It splits the words of a line at spaces, and prints `---` after the output of each call. It stops at the first call that
fails, and takes only a call that the app answers.

</details>

<details>
<summary><code>schema</code> — Prints the JSON Schema of <code>spot.toml</code>.</summary>

## schema

`openspot schema`

An editor checks the file with it.

</details>

<details>
<summary><code>schema words</code> — Prints the words of each use and event.</summary>

## schema words

`openspot schema words`

It prints them as JSON, which openspot.sh shows on the page of a spot.

</details>

<details>
<summary><code>types</code> — Writes the types for a spot.</summary>

## types

`openspot types [id]`

It writes `openspot.d.ts` beside a `.js` spot, and `Openspot.swift` beside the views of a spot, and prints each file.
With no id, it takes the spot of the current folder.

</details>

<details>
<summary><code>spot new</code> — Writes a spot folder that works.</summary>

## spot new

`openspot spot new <name> [--from <kind>]`

The kind is `button`, `list`, `number` or `form`.

</details>

<details>
<summary><code>spot build</code> — Runs a spot's <code>build</code> when it's due.</summary>

## spot build

`openspot spot build <id | folder>`

It's due when a file of the folder is newer than the program.

</details>

<details>
<summary><code>spot test</code> — Runs a spot's tests.</summary>

## spot test

`openspot spot test <id | folder>`

It runs the `test` of `spot.toml` in the spot's folder, and fails with the last line of a test that fails. A spot with
no `test` passes.

</details>

<details>
<summary><code>spot run</code> — Runs one word of a spot, checked.</summary>

## spot run

`openspot spot run <id> [call] [--dry-run] [value]...`

It runs the word as the app would, with its inputs checked and its bindings live, and prints its frame and values.

- Each argument after the word is an input, `<name>=<value>`.
- `--dry-run` runs an action with `dry-run = true` as a read, which prints what it would do and changes nothing.

</details>

<details>
<summary><code>spot actions</code> — Prints the actions of a spot, with schemas.</summary>

## spot actions

`openspot spot actions [id]`

It prints each action of the spot, or of every spot, and each command of its uses, with their inputs and outputs as JSON
Schema.

</details>

<details>
<summary><code>spot log</code> — Prints the last calls of a spot.</summary>

## spot log

`openspot spot log <id>`

Each call has its stdin, stdout, stderr and exit code.

</details>

<details>
<summary><code>spot stats</code> — Prints what each spot cost and used.</summary>

## spot stats

`openspot spot stats [--days <n>] [--spot <id>] [--by version] [--json | --openmetrics]`

[Spot stats](spot-stats.md) explains each flag and key.

</details>

<details>
<summary><code>check spots</code> — Builds, loads and runs each spot once.</summary>

## check spots

`openspot check spots [--json] [folder]`

It runs each `build` that is due, runs each spot of the folder once, and prints a `fault` block for each error. It loads
a remote spot but sends no word to its server.

- A call that [the sandbox](sandbox.md) refuses, such as `/usr/bin/open`, or `curl` without the use `network`, is a fault that
  names the call to make in its place or the use to add.
- On stderr, it notes each spot that takes a way past a shell script.

</details>

<details>
<summary><code>check sheet</code> — Reports the faults of a sheet on stdin.</summary>

## check sheet

`openspot check sheet`

</details>

<details>
<summary><code>check spot</code> — Prints what Openspot found in a spot you changed.</summary>

## check spot

`openspot check spot <id>`

Openspot checks each spot of your spots folder when one of its files changes, as [`check spots`](#check-spots) does, and draws its
card, its sheet and its samples. This command waits for the check of the last change, then prints each fault, or `No faults.`, and the
path of each picture. It only reads files, so an agent can run it in a sandbox.

| Code | Means                                                             |
| ---- | ----------------------------------------------------------------- |
| `0`  | It has no fault.                                                  |
| `1`  | It has a fault, and the check draws no picture until you fix it.  |
| `5`  | Openspot didn't check it, such as when the app isn't running.     |

</details>

<details>
<summary><code>render sheet</code> — Draws the sheet on stdin to a picture.</summary>

## render sheet

`openspot render sheet [--view <file>] <file.png>`

`--view` draws it with a view from a Swift file.

</details>

<details>
<summary><code>render card</code> — Draws the card of a sheet.</summary>

## render card

`openspot render card <size> <file.png>`

The sheet comes on stdin. The size is such as `wide`.

</details>

<details>
<summary><code>render spot</code> — Draws the sheet or card of a spot.</summary>

## render spot

`openspot render spot <id> [--sample <name>] [--card <size>] [--light] <file.png>`

It draws the sheet, or the card with `--card`, in dark, or in light with `--light`. `--sample` draws one of its samples,
such as `1-sunny-morning`, and runs none of its code.

</details>

<details>
<summary><code>render panel</code> — Draws the panel, or the Hub window.</summary>

## render panel

`openspot render panel [--arrange] [--at <id>] [--group <grouping>] [--tab <tab>] [--hide-pane] [--hide-list] [--menu-at <x,y>] [--actions-at <x,y>] [--drag <id,x,y>] [--from <x,y>] [--place <place>] [--fold <groups>] [--point <row,column>] [--zoom <zoom>] [--smallest] [--search <query>] [--open <id>] [--peek] [--hold] [--light] <file.png>`

It draws the panel with each installed spot on it, in dark, or in light with `--light`.

- `--search` alone draws what a search finds, and `--hold` the panel while `⌘` is held.
- `--open` draws the sheet of a spot open, and `--peek` its [peek](../show/peek.md) beside it.
- `--arrange` draws the Hub window, with the words of `--search` in its search. These flags then change what it shows:

| Flag                         | Does                                                                                                                                 |
| ---------------------------- | ------------------------------------------------------------------------------------------------------------------------------------ |
| `--at`                       | Chooses an item, such as `clock`, several, such as `clock,notes`, or `none`.                                                         |
| `--group`                    | Groups the list by `none`, `location` or `panel`.                                                                                    |
| `--tab`                      | Opens the tab `settings`, `spots` or `store`.                                                                                        |
| `--hide-pane`, `--hide-list` | Draws it without its panel pane, or without its list.                                                                                |
| `--smallest`                 | Draws it at its smallest width.                                                                                                      |
| `--menu-at`                  | Opens the menu of a right click at a point of the window.                                                                            |
| `--actions-at`               | Opens the ⋯ menu of the details of a click at a point, with its first submenu open.                                                  |
| `--drag`                     | Picks up a spot from the pane, the list or, at the point that `--from` names, its page, and holds it at its point of the window.      |
| `--fold`                     | Folds the sections it names, such as `Featured,New`.                                                                                 |
| `--point`                    | Puts the pointer on the empty slot of the pane at a row and a column, such as `3,1`.                                                 |
| `--zoom`                     | Draws the panel in the pane at `fit`, `half`, `threeQuarters` or `full` size.                                                        |
| `--place`                    | Puts the pointer on the row of the spot's page that it names, such as `search` or `search-items`, and draws its preview.                     |

</details>

<details>
<summary><code>render float</code> — Draws a spot in its float.</summary>

## render float

`openspot render float <id> [--size <width>x<height>] [--peek] [--light] <file.png>`

`--size` draws a float that people can resize at that size, such as `560x600`, and `--peek` shows its peek beside it.

</details>

<details>
<summary><code>render settings</code> — Draws a page of Settings.</summary>

## render settings

`openspot render settings [--at <where>] [--light] [--smallest] <file.png>`

It draws the page as the Hub window shows it, at a place that [`app settings`](commands-panel.md#app-settings) takes.
`--smallest` draws it at its smallest width.

</details>

<details>
<summary><code>render playground</code> — Draws the Playground window.</summary>

## render playground

`openspot render playground [--at <page>] [--light] <file.png>`

`--at` takes a page as `playground open` does.

</details>

<details>
<summary><code>render timeline</code> — Draws the Timeline window with made-up entries.</summary>

## render timeline

`openspot render timeline [--light] <file.png>`

The entries cover the last week. It never reads your own Timeline.

</details>

<details>
<summary><code>render store</code> — Draws the Store page of a spot.</summary>

## render store

`openspot render store [--place <name>] [--sample <id>] [--light] <id> <file.png>`

It draws the page as the Hub window shows it, at My spots or at the place that `--place` names, such as `Openspot`.
`--sample` picks its sample.

</details>

<details>
<summary><code>playground open</code> — Opens the Playground at a page.</summary>

## playground open

`openspot playground open [<page>]`

A page is such as `block/text`, `example/<name>` or `mine/<name>`.

</details>

<details>
<summary><code>prompt new</code> — Prints a prompt to build a spot.</summary>

## prompt new

`openspot prompt new <words>...`

The words say what the spot does. The prompt is for a coding agent.

</details>

<details>
<summary><code>prompt change</code> — Prints a prompt to change a spot.</summary>

## prompt change

`openspot prompt change <id> [--failure <text>] [words]...`

The words say the change. The prompt holds what the stats counted of the spot over 14 days.

- With no words, its goal follows those counts, or else a review of the spot.
- For a spot that doesn't load, it gives the reasons, and asks to make it load again.

</details>

<details>
<summary><code>prompt theme</code> — Prints a prompt to change a theme.</summary>

## prompt theme

`openspot prompt theme <name> <words>...`

The words say the change.

</details>
