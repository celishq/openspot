# Build and check

These commands build, run, check and draw a spot, and print the guide and prompts:

```sh
openspot spot new ports
openspot spot run ports show
openspot check spots
```

[Build and check a spot](../build-and-check-a-spot.md) shows how these commands work together.

| Command | What it does |
| --- | --- |
| [`guide`](#guide) | Prints the docs map, or one part. |
| [`help`](#help) | Prints the verbs, or those of a noun. |
| [`version`](#version) | Prints the version of Openspot. |
| [`batch`](#batch) | Runs one call for each line of stdin. |
| [`schema`](#schema) | Prints the JSON Schema of `spot.toml`. |
| [`types`](#types) | Writes the types for a spot. |
| [`spot new`](#spot-new) | Writes a spot folder that works. |
| [`spot build`](#spot-build) | Runs a spot's `build` when it's due. |
| [`spot run`](#spot-run) | Runs one word of a spot, checked. |
| [`spot actions`](#spot-actions) | Prints the actions of a spot, with schemas. |
| [`spot log`](#spot-log) | Prints the last calls of a spot. |
| [`spot stats`](#spot-stats) | Prints what each spot cost and used. |
| [`check spots`](#check-spots) | Builds, loads and runs each spot once. |
| [`check sheet`](#check-sheet) | Reports the faults of a sheet on stdin. |
| [`render sheet`](#render-sheet) | Draws the sheet on stdin to a picture. |
| [`render card`](#render-card) | Draws the card of a sheet. |
| [`render spot`](#render-spot) | Draws the sheet or card of a spot. |
| [`render panel`](#render-panel) | Draws the panel, or the Hub window. |
| [`render settings`](#render-settings) | Draws a page of Settings. |
| [`render playground`](#render-playground) | Draws the Playground window. |
| [`render store`](#render-store) | Draws the Store page of a spot. |
| [`playground open`](#playground-open) | Opens the Playground at a page. |
| [`prompt new`](#prompt-new) | Prints a prompt to build a spot. |
| [`prompt change`](#prompt-change) | Prints a prompt to change a spot. |
| [`prompt theme`](#prompt-theme) | Prints a prompt to change a theme. |

## guide

`openspot guide [address | --all | --find <words>...]`

Prints the map of the docs, with the address and the size of each part.

- An address prints one part, such as a page, a page/section, or the row of a key, a block, a class or a command.
- `--find` lists each part that holds every word, and `--all` prints the whole guide.

## help

`openspot help [noun [verb]] [--json]`

Prints every verb, grouped by what it's for, or the verbs of a noun and its guide when it has one.

## version

`openspot version`

Prints the version of Openspot, as `openspot --version` does.

## batch

`openspot batch`

Runs one call for each line of stdin, its words split at spaces, and prints `---` after the output of each.

- It stops at the first call that fails, and takes only a call that the app answers.

## schema

`openspot schema`

Prints the JSON Schema of `spot.toml`, which an editor checks the file with.

## types

`openspot types [id]`

Writes the types of a `.js` spot to `openspot.d.ts` beside it, and the types of a view to `Openspot.swift` beside the
views of a spot, and prints each file.

- With no id, it writes them for the spot of the current folder.

## spot new

`openspot spot new <name> [--from kind]`

Writes a spot folder that works, from the kind `button`, `list`, `number` or `form`. Needs `spots`.

## spot build

`openspot spot build <id>`

Runs the `build` of a spot's `spot.toml` when a file of its folder is newer than its program. Needs `spots`.

## spot run

`openspot spot run <id> [call] [--dry-run] [value]...`

Runs one word of a spot as the app would, with its inputs checked and its bindings live, and prints its frame and
values. Needs `spots`.

- Each argument after the word is an input, `<name>=<value>`.
- `--dry-run` runs an action with `dry-run = true` as a read, which prints what it would do and changes nothing.

## spot actions

`openspot spot actions [id]`

Prints each action of a spot, or of every spot, and each command of its uses, with their inputs and outputs as JSON
Schema.

## spot log

`openspot spot log <id>`

Prints the last calls of a spot, with their stdin, stdout, stderr and exit code. Needs `spots`.

## spot stats

`openspot spot stats [--days n] [--spot id] [--by version] [--json | --openmetrics]`

Prints what each spot cost and used.

- [The stats guide](../../app/Help/stats.md) explains each row and flag.

## check spots

`openspot check spots [--json] [folder]`

Runs each `build` that is due, loads and runs each spot of the folder once, and prints a `fault` block for each error.

- On stderr, it notes each spot that takes a way past a shell script, and each that tells another app to act with
  `osascript`, which the spot sandbox refuses.

## check sheet

`openspot check sheet`

Reports the faults of a sheet on stdin.

## render sheet

`openspot render sheet [--view file] <file.png>`

Draws the sheet on stdin to a picture, with its view from a Swift file.

## render card

`openspot render card <size> <file.png>`

Draws the card of the sheet on stdin at a size, such as `wide`, to a picture.

## render spot

`openspot render spot <id> [--sample <name>] [--card <size>] [--light] <file.png>`

Draws the sheet of an installed spot, or with `--card` its card, in the dark appearance, or the light one with
`--light`.

- With `--sample`, it draws one of its samples, such as `1-sunny-morning`, and runs none of its code.

## render panel

`openspot render panel [--arrange] [--at <id>] [--view <view>] [--group <grouping>] [--tab <tab>] [--hide-pane] [--hide-list] [--signers] [--menu-at <x,y>] [--actions-at <x,y>] [--drag <id,x,y>] [--from <x,y>] [--place <place>] [--fold <groups>] [--point <row,column>] [--zoom <zoom>] [--smallest] [--search <query>] [--hold] [--light] <file.png>`

Draws the panel with each installed spot on it, dark or light.

<details><summary>Details</summary>

- `--search` alone draws what a search finds.
- `--hold` draws the panel while `⌘` is held.
- `--arrange` draws the Hub window, with the words of `--search` in its search. These flags then change what it
  shows:
  - `--at` chooses an item, such as `clock`, none of them with `none`, or several with a list such as `clock,notes`.
  - `--view` shows the list as `icon` or `list`, and `--group` groups it by `none`, `location` or `panel`.
  - `--tab` opens the tab of the list, `settings`, `spots` or `store`.
  - `--hide-pane` draws it without its panel pane, `--hide-list` without its list, `--signers` with the sheet of who
    signed the spot that `--at` names, and `--smallest` at its smallest width.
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

## render settings

`openspot render settings [--at <where>] [--light] [--smallest] <file.png>`

Draws a page of Settings as the Hub window shows it, opened at a place as `app settings --at` opens it, dark or
light.

- `--smallest` draws it at its smallest width.

## render playground

`openspot render playground [--at <page>] [--light] <file.png>`

Draws the Playground window, opened at a page as `playground open` opens it, dark or light.

## render store

`openspot render store [--place <name>] [--sample <id>] [--light] <id> <file.png>`

Draws the page of a spot of the Store as the Hub window shows it, dark or light, at My spots or at the place that
`--place` names, such as `Openspot`.

- `--sample` picks its sample.

## playground open

`openspot playground open [<page>]`

Opens the Playground, at a page such as `block/text`, `example/<name>` or `mine/<name>`. Fails in a read.

## prompt new

`openspot prompt new <words>...`

Prints a prompt that asks a coding agent to build a spot that does what the words say.

## prompt change

`openspot prompt change <id> [--failure <text>] [words]...`

Prints a prompt that asks a coding agent to change a spot as the words say, with what the stats counted of it over 14
days.

- With no words, its goal follows those counts, or else a review of the spot.

## prompt theme

`openspot prompt theme <name> <words>...`

Prints a prompt that asks a coding agent to change a theme as the words say.
