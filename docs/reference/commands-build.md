# Build and check

These commands build, run, check and draw a spot, and print the guide and prompts:

```sh
openspot spot new ports
openspot spot run ports show
openspot check spots
```

[Build and check a spot](../build-and-check-a-spot.md) shows how these commands work together.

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

<details>
<summary><code>guide</code> — Prints the docs map, or one part.</summary>

## guide

`openspot guide [address | --all | --find <words>...]`

Needs no use. Works in a read. Any spot can run it.

Prints the map of the docs, with the address and the size of each part.

- An address prints one part, such as a page, a page/section, or the row of a key, a block, a class or a command.
- `--find` lists each part that holds every word, and `--all` prints the whole guide.

</details>

<details>
<summary><code>help</code> — Prints the verbs, or those of a noun.</summary>

## help

`openspot help [noun [verb]] [--json]`

Needs no use. Works in a read. Any spot can run it.

Prints each noun under the page that holds its commands. With a noun, it prints a line for each verb, and with a
verb, that verb's entry of these pages. `--json` prints each verb with its form, its gist, its page, its effect and
whether it needs the app.

</details>

<details>
<summary><code>version</code> — Prints the version of Openspot.</summary>

## version

`openspot version`

Needs no use. Works in a read. Any spot can run it.

Prints the version of Openspot, as `openspot --version` does.

</details>

<details>
<summary><code>batch</code> — Runs one call for each line of stdin.</summary>

## batch

`openspot batch`

Needs no use. Works in a read. Any spot can run it.

Runs one call for each line of stdin, its words split at spaces, and prints `---` after the output of each.

- It stops at the first call that fails, and takes only a call that the app answers.

</details>

<details>
<summary><code>schema</code> — Prints the JSON Schema of <code>spot.toml</code>.</summary>

## schema

`openspot schema`

Needs no use. Works in a read. Any spot can run it.

Prints the JSON Schema of `spot.toml`, which an editor checks the file with.

</details>

<details>
<summary><code>types</code> — Writes the types for a spot.</summary>

## types

`openspot types [id]`

Needs no use. Works in a read. Any spot can run it.

Writes the types of a `.js` spot to `openspot.d.ts` beside it, and the types of a view to `Openspot.swift` beside the
views of a spot, and prints each file.

- With no id, it writes them for the spot of the current folder.

</details>

<details>
<summary><code>spot new</code> — Writes a spot folder that works.</summary>

## spot new

`openspot spot new <name> [--from kind]`

Needs `spots`. Works in a read. Any spot can run it.

Writes a spot folder that works, from the kind `button`, `list`, `number` or `form`.

</details>

<details>
<summary><code>spot build</code> — Runs a spot's <code>build</code> when it's due.</summary>

## spot build

`openspot spot build <id | folder>`

Needs `spots`. Works in a read. Any spot can run it.

Runs the `build` of a spot's `spot.toml` when a file of its folder is newer than its program.

</details>

<details>
<summary><code>spot test</code> — Runs a spot's tests.</summary>

## spot test

`openspot spot test <id | folder>`

Needs `spots`. Works in a read. Any spot can run it.

Runs the `test` of a spot's `spot.toml` in its folder, and fails with the last line of a test that fails. A spot with no
`test` passes.

</details>

<details>
<summary><code>spot run</code> — Runs one word of a spot, checked.</summary>

## spot run

`openspot spot run <id> [call] [--dry-run] [value]...`

Needs `spots`. Works in a read. Any spot can run it.

Runs one word of a spot as the app would, with its inputs checked and its bindings live, and prints its frame and
values.

- Each argument after the word is an input, `<name>=<value>`.
- `--dry-run` runs an action with `dry-run = true` as a read, which prints what it would do and changes nothing.

</details>

<details>
<summary><code>spot actions</code> — Prints the actions of a spot, with schemas.</summary>

## spot actions

`openspot spot actions [id]`

Needs no use. Works in a read. Any spot can run it.

Prints each action of a spot, or of every spot, and each command of its uses, with their inputs and outputs as JSON
Schema.

</details>

<details>
<summary><code>spot log</code> — Prints the last calls of a spot.</summary>

## spot log

`openspot spot log <id>`

Needs `spots`. Works in a read. Any spot can run it.

Prints the last calls of a spot, with their stdin, stdout, stderr and exit code.

</details>

<details>
<summary><code>spot stats</code> — Prints what each spot cost and used.</summary>

## spot stats

`openspot spot stats [--days n] [--spot id] [--by version] [--json | --openmetrics]`

Needs no use. Works in a read. Any spot can run it.

Prints what each spot cost and used.

- [The stats guide](spot-stats.md) explains each row and flag.

</details>

<details>
<summary><code>check spots</code> — Builds, loads and runs each spot once.</summary>

## check spots

`openspot check spots [--json] [folder]`

Needs no use. Works in a read. Any spot can run it.

Runs each `build` that is due, loads and runs each spot of the folder once, and prints a `fault` block for each error.
It loads a remote spot but sends no word to its server.

- A call that [the sandbox](sandbox.md) refuses, such as `pbcopy`, is a fault that names the call to make in its place.
- On stderr, it notes each spot that takes a way past a shell script, and each that tells another app to act with
  `osascript`, which the spot sandbox refuses.

</details>

<details>
<summary><code>check sheet</code> — Reports the faults of a sheet on stdin.</summary>

## check sheet

`openspot check sheet`

Needs no use. Works in a read. Any spot can run it.

Reports the faults of a sheet on stdin.

</details>

<details>
<summary><code>render sheet</code> — Draws the sheet on stdin to a picture.</summary>

## render sheet

`openspot render sheet [--view file] <file.png>`

Needs no use. Works in a read. Any spot can run it.

Draws the sheet on stdin to a picture, with its view from a Swift file.

</details>

<details>
<summary><code>render card</code> — Draws the card of a sheet.</summary>

## render card

`openspot render card <size> <file.png>`

Needs no use. Works in a read. Any spot can run it.

Draws the card of the sheet on stdin at a size, such as `wide`, to a picture.

</details>

<details>
<summary><code>render spot</code> — Draws the sheet or card of a spot.</summary>

## render spot

`openspot render spot <id> [--sample <name>] [--card <size>] [--light] <file.png>`

Needs no use. Works in a read. Any spot can run it.

Draws the sheet of an installed spot, or its card with `--card`, dark or light.

- With `--sample`, it draws one of its samples, such as `1-sunny-morning`, and runs none of its code.

</details>

<details>
<summary><code>render panel</code> — Draws the panel, or the Hub window.</summary>

## render panel

`openspot render panel [--arrange] [--at <id>] [--view <view>] [--group <grouping>] [--tab <tab>] [--hide-pane] [--hide-list] [--menu-at <x,y>] [--actions-at <x,y>] [--drag <id,x,y>] [--from <x,y>] [--place <place>] [--fold <groups>] [--point <row,column>] [--zoom <zoom>] [--smallest] [--search <query>] [--hold] [--light] <file.png>`

Needs no use. Works in a read. Any spot can run it.

Draws the panel with each installed spot on it, dark or light.

- `--search` alone draws what a search finds.
- `--hold` draws the panel while `⌘` is held.
- `--arrange` draws the Hub window, with the words of `--search` in its search. These flags then change what it
  shows:
  - `--at` chooses an item, such as `clock`, none of them with `none`, or several with a list such as `clock,notes`.
  - `--view` shows the list as `icon` or `list`, and `--group` groups it by `none`, `location` or `panel`.
  - `--tab` opens the tab of the list, `settings`, `spots` or `store`.
  - `--hide-pane` draws it without its panel pane, `--hide-list` without its list, and `--smallest` at
    its smallest width.
  - `--menu-at` opens the menu of a right click at a point of the window, and `--actions-at` the ⋯ menu of the details
    of a click at a point, with its first submenu open.
  - `--drag` picks up a spot from the pane or the list, or from a tile at the point of the window that `--from` names,
    and holds it at its point of the window.
  - `--fold` folds the sections it names, such as `Featured,New`.
  - `--point` puts the pointer on the empty slot of the pane at a row and a column, such as `3,1`.
  - `--zoom` draws the panel in the pane at `fit`, `half`, `threeQuarters` or `full` size.
  - `--place` puts the pointer on the row of Open It that it names, such as `search` or `search-items`, and
    draws its preview.

</details>

<details>
<summary><code>render settings</code> — Draws a page of Settings.</summary>

## render settings

`openspot render settings [--at <where>] [--light] [--smallest] <file.png>`

Needs no use. Works in a read. Any spot can run it.

Draws a page of Settings as the Hub window shows it, opened at a place as `app settings --at` opens it, dark or
light.

- `--smallest` draws it at its smallest width.

</details>

<details>
<summary><code>render playground</code> — Draws the Playground window.</summary>

## render playground

`openspot render playground [--at <page>] [--light] <file.png>`

Needs no use. Works in a read. Any spot can run it.

Draws the Playground window, opened at a page as `playground open` opens it, dark or light.

</details>

<details>
<summary><code>render timeline</code> — Draws the Timeline window with made-up entries.</summary>

## render timeline

`openspot render timeline [--light] <file.png>`

Needs no use. Works in a read. Any spot can run it.

Draws the Timeline window, as `timeline open` opens it, with made-up entries over the last week, dark or light. It never
reads your own Timeline.

</details>

<details>
<summary><code>render store</code> — Draws the Store page of a spot.</summary>

## render store

`openspot render store [--place <name>] [--sample <id>] [--light] <id> <file.png>`

Needs no use. Works in a read. Any spot can run it.

Draws the page of a spot of the Store as the Hub window shows it, dark or light, at My spots or at the place that
`--place` names, such as `Openspot`.

- `--sample` picks its sample.

</details>

<details>
<summary><code>playground open</code> — Opens the Playground at a page.</summary>

## playground open

`openspot playground open [<page>]`

Needs no use. Fails in a read. Any spot can run it.

Opens the Playground, at a page such as `block/text`, `example/<name>` or `mine/<name>`.

</details>

<details>
<summary><code>prompt new</code> — Prints a prompt to build a spot.</summary>

## prompt new

`openspot prompt new <words>...`

Needs no use. Works in a read. Any spot can run it.

Prints a prompt that asks a coding agent to build a spot that does what the words say.

</details>

<details>
<summary><code>prompt change</code> — Prints a prompt to change a spot.</summary>

## prompt change

`openspot prompt change <id> [--failure <text>] [words]...`

Needs no use. Works in a read. Any spot can run it.

Prints a prompt that asks a coding agent to change a spot as the words say, with what the stats counted of it over 14
days.

- With no words, its goal follows those counts, or else a review of the spot.
- For a spot that doesn't load, it gives the reasons, and asks to make it load again.

</details>

<details>
<summary><code>prompt theme</code> — Prints a prompt to change a theme.</summary>

## prompt theme

`openspot prompt theme <name> <words>...`

Needs no use. Works in a read. Any spot can run it.

Prints a prompt that asks a coding agent to change a theme as the words say.

</details>
