# spots, store and examples — conventions

These rules hold for the core spots in `core/`, the spots the project publishes to the relay store, in `store/` and the spots in `examples/`. A spot follows the contract in
[SPOTS.md](../SPOTS.md), not the rules of the app's code in [AGENTS.md](../AGENTS.md).

## Rules

- A spot folder describes each of its spots in its `spot.toml`, as [spot.toml](../docs/reference/spot-toml.md) shows.
  A script holds no header.
- A spot's `detail` reads like a subtitle of an Apple app: 30 characters or fewer, sentence case, no full stop, and
  what the person gets rather than how it works. A spot you act with starts with a verb, such as `Keep your Mac awake`,
  and a spot you watch names what it shows, such as `Your events and reminders`. Say "your" for what is the person's.
- A store spot's `readme.md` has one form, in 150 words or fewer and with no heading: one sentence of what you get,
  which does not repeat its `detail`; a list of its tasks, each `- **<Task>.** To <goal>, press <key>.`, the most common
  first, with a setting named only inside the task it changes; and last what it reads, writes and sends over the network. `StorePageTests` checks it.
- A store spot that draws keeps 2 to 4 samples: its card at its best first, then its main act, then an empty or edge
  state, such as `2-nothing-waiting`. A spot with a recipe in `scripts/samples/` saves each of them from it.
- A spot may hold comments.
- A spot asks another app to act through an `openspot` command, or names `full-access` in its uses. macOS refuses each
  Apple event from the spot sandbox, so `osascript` can only script locally there. `SpotCheckTests` fails
  on a call that a shipped spot's sandbox refuses.
- A spot is signed and shared alone, so it keeps its own copy of the Swift files that staying spots share:
  `sources/link.swift`, its calls and frames, and `sources/openspot.swift`, which runs a command. Change them in
  `examples/shot.spot`, then copy each into the others; put what one spot adds in a file of its own.
  `scripts/check-spots.sh` fails on a copy that differs.
- A spot keeps its state in `OPENSPOT_DATA`. A folder from `mktemp` that the spot removes is not state.
- A core or store spot does no work all day: it reads on an event, never on a clock. An example may poll, and its readme
  says so. The one exception is a [job](../docs/reference/protocol.md#how-a-run-ends) that a person's act started: it may
  tick while it runs, such as to show the time it has left, and its ticks end with it.
- A spot's view moves only while `spot.isShown` is true, with SwiftUI's own motion or a moving piece that Openspot
  gives it, such as `spot.media`. [Drawing](../AGENTS.md#drawing) says what each frame may cost.
- The action that adds to a spot's list is its first item, pinned to the top, with
  [`pin=top`](../docs/reference/blocks.md#items).
- A spot's own app, such as the board of Draw, keeps its own motion. The curves of `app/Shell/Surface/SpotMotion.swift`
  are for the panel.

## The app's own words

The spots of `core/openspot.spot/` are parts of the app, such as Settings and New spot, and take a few words that no
other spot gets. In any other spot, `edits`, `starts`, `shown` and the keys of an action below are unknown keys, except `offers`,
`account` is removed from its uses, and the variables are absent. `builtin` names these spots to the others.

```toml
title = "New spot"
edits = "spots"
```

| Word                    | Where       | Does                                                                                           |
| ----------------------- | ----------- | ---------------------------------------------------------------------------------------------- |
| `edits`                 | `spot.toml` | `edits = "spots"`: its sheet is also the Edit sheet of each spot. |
| `starts`                | `spot.toml` | `starts = "first-launch"`: its sheet opens in place of the panel when Openspot first starts. `starts = "access"`: its sheet opens when a spot needs a permission of macOS, and draws the grant that `openspot access grant` prints. `starts = "shortcut"`: its sheet opens at `openspot setting change key.<action>`, with the spot and the key as its route, and records the shortcut. `starts = "alias"`: its sheet opens at Set Alias… in a `⌘K` menu, with what to name as its route. |
| `offers`                | an action   | [Add an action to every card](../docs/connect/other-spots.md#add-an-action-to-every-card) says what `["actions"]` does in every spot. Only an action of the app joins the menu's own groups, with no title: `use` puts it with Open, `away` with Move to Trash, and neither with Settings, such as `["actions mine, away"]`. |
| `when`                  | an action   | In a JavaScript spot, the name of a function that gets the card's spot id and its origin, and returns whether the offered action shows. The ⌘K menu waits 2 ms for it. |
| `shortcut`              | an action   | The standard key of an offered action, as a button's `shortcut`.                               |
| `account`               | `uses`      | It may reach the account key; [account](../docs/reference/spot-toml.md#account) says how.                    |
| `shown`                 | the root    | `shown=true` puts the spot's card on the panel, and `shown=false` takes it off.                 |
| `OPENSPOT_CONFIG`       | a variable  | The folder of the config.                                                                      |
| `OPENSPOT_SPOTS`        | a variable  | The spots folder, when it isn't `spots` in the config folder.                                  |
| `OPENSPOT_EDIT`         | a variable  | In the Edit sheet: the id of the spot it changes.                                              |
| `OPENSPOT_EDIT_FILE`    | a variable  | In the Edit sheet: the file of that spot.                                                      |
| `OPENSPOT_EDIT_FAILURE` | a variable  | In the Edit sheet: why that spot does not load, or its last failure.                                             |

The spots of the app share one folder. `[scripts.<name>]` in its `spot.toml` describes one of them: its `main` names its
file, such as `main = "snooze.sh"`, and it takes the keys and tables of the top level under it, such as `[scripts.snooze.actions.pick]`, and its id is `openspot/<name>`.

## Checks

`make verify` runs `scripts/check-spots.sh`. It fails on a core spot with `every` in its `[on]`, and on a spot that names
`TMPDIR` or `/tmp` outside `mktemp`. `scripts/breaks/spot-clocks.txt` and `scripts/breaks/spot-state.txt` list
today's breaks, and `scripts/breaks/spot-parts.txt` those of Confetti and Windows, which go when each is next signed. The comment and motion checks scan only `app/` and `scripts/`.

A spot's tests of its own code live in its `tests` folder, and its `test` names the command that runs them, such as
`sh tests/run.sh`. `make verify` runs each one through `scripts/spot-tests.sh`. A test that drives a spot through Openspot
stays in `app/Tests`. A share signs the `tests` folder with the rest, and Openspot never runs it on its own.
