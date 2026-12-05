# Run an action by name

An action is a call that waits for its answer. It takes typed inputs and gives typed outputs, and exactly one spot
answers it. You'll build Water: type `drink` in the panel, press Return, and Openspot counts one more glass. A button,
a row, an agent or another spot runs the same action by its name and reads the total it gives back.

## The spot

`water.spot/spot.toml`:

```text
main = "water.sh"
title = "Water"
icon = "drop"

[actions.drink]
title = "Drink a glass"
detail = "Counts one more glass of water."
icon = "cup.and.saucer"
inputs.glasses = { type = "number", default = 1 }
outputs.total = "number"
```

`water.spot/water.sh`:

```text
#!/bin/sh
log="$OPENSPOT_DATA/glasses"
case "$1" in
  drink)
    sed -n 's/^input.glasses=//p' >> "$log"
    printf 'out=\ntotal=%s\n' "$(awk '{ sum += $1 } END { print sum }' "$log")"
    ;;
esac
```

Type `drink` in the panel. Drink a glass shows, with its icon and its `detail` under it. Press Return, and Water keeps one more glass.

## How it works

Each `[actions.<id>]` table is one action. Its `title` is the name people search for, and its `detail` the line under
it, which an agent reads too. Its id is the word Openspot runs: Return on Drink a glass runs `water.sh drink`. An id has no dot.

A call goes one way and its answer comes back:

```text
  Openspot                           caller                     Water
      | <-- drink, input.glasses=2 ---- |                         |
      | checks each input               |                         |
      | -------------------- water.sh drink --------------------> |
      | <-------------------- out= total=3 ---------------------- |
      | -------- out= total=3 --------> |                         |
```

`inputs.glasses` is a value the action takes. Openspot sends it on stdin:

```ini
input.glasses=1
```

Nobody typed a number here, so Openspot sent the `default`. Openspot checks each input against its type first.
`glasses=two` fails, and the script doesn't run.

`outputs.total` is a value the action gives back. The script answers with an `out=` block, whose `total=` line holds
it. An `out=` block is data: it draws nothing. `$OPENSPOT_DATA` is a folder Openspot gives your spot to keep its files in.

An action acts: it may change the Mac, and the timeline keeps each run.

## Run it from anywhere

The same action runs from each of these places, with the same inputs and the same outputs.

- The panel runs an action with a `title` from its search, from your spot's `⌘K` menu, and from a key people record.
- A button runs the action of its id, so `button=drink` in a frame runs Drink a glass. A row runs the action of its
  `action=`, such as `action=drink`. A button, a field, a row and a view run only an action that `[actions]` declares;
  `press`, which a selected block runs with no `action=`, needs no line. An action with no inputs and no title is one line, such as `[actions.trash]`.
- An agent, or you in the terminal, runs it with `openspot spot run`.
- Another spot binds Water and runs `openspot run water.drink glasses=2 --out total`.
  [Talk to other spots](../connect/other-spots.md) shows how.

From the terminal, it looks like this:

```text
openspot spot run water drink glasses=2
```

It prints the answer:

```ini
out=
total=3
```

An input of type `[file]` takes the files people drop on your card or hand it with Tab. `takes = ["png"]` narrows
which files it takes. Each action of a spot can have one; when several take a drop, the `⌘K` menu offers them, as
[How it takes it](../connect/attachments.md#how-it-takes-it) shows.

## How a call ends

| Answer                        | Exit | The caller gets                                   |
| ----------------------------- | ---- | ------------------------------------------------- |
| `out=` with each output       | `0`  | The outputs.                                      |
| `error=` with a message       | `1`  | A failure. `link=` adds a page that helps fix it. |
| a wrong input                 | `2`  | A failure, before the script runs.                |
| the person closes what it showed | `4` | Nothing. That's not a failure.                 |

An action may ask the person before it answers, with a [form](forms.md) or a view. A view ends the call with
`spot.send`, and the action's next run answers `out=`. By default a run has 60
seconds, and a run that waits on the person has no limit.

## Dry-run

Reset water empties the log, and that can't be undone. With `dry-run = true`, it first shows what it would do:

```text
[actions.reset]
title = "Reset water"
icon = "arrow.counterclockwise"
dry-run = true
```

```text
#!/bin/sh
log="$OPENSPOT_DATA/glasses"
case "$1" in
  reset)
    if [ "$(sed -n 's/^input.openspot.dry-run=//p')" = true ]; then
      printf 'frame=\n\ntext=plan\nvalue=Removes %s glasses\n' "$(wc -l < "$log" | tr -d ' ')"
    else
      rm -f "$log"
    fi
    ;;
esac
```

Return on Reset water first runs `water.sh reset` with `input.openspot.dry-run=true`. That run is a read: it prints what the
action would do and changes nothing. The person sees Removes 3 glasses, and Return runs it for real.

An agent asks for the same preview:

```text
openspot spot run water reset --dry-run
```

Give a dry-run only to an act that can't be undone, such as `rm`. An act that can be undone, such as a move to the
Trash, just happens and names what it moved. An action with no dry-run can still ask with `confirm`: the first Return
shows its words, and the second runs it.

## Where actions show

Water's actions have titles, so Water has no sheet, and pressing its card runs its first action, Drink a glass. A spot
like this gets a sheet only when `[on]` names an event or `every`, or `places` holds `"search"`.

Search finds it too. Press `⌘,` on it there, and Settings opens at Water, with a key for each action.

## The keys of an action

| Key              | Is                                                          |
| ---------------- | ----------------------------------------------------------- |
| `title`          | The name people run it by. With none, only a button, a row or another spot runs it. |
| `detail`         | One line under the title, in the `⌘K` menu and the search, and for agents. |
| `icon`           | An SF Symbol or an emoji.                                   |
| `dry-run`        | `true` runs it first as a read, which prints what it would do. |
| `confirm`        | The words that ask people to press a second time, for an action with no dry-run. |
| `inputs.<name>`  | A value it takes: a type, or a table with `type`, `default` and `required`. |
| `outputs.<name>` | A value it gives back, as a key of its `out=` block.        |

An input or an output takes one of the [types](../reference/spot-toml.md#types), such as `text`, `number` or a list
such as `[file]`. An action's id can't be one
of the [reserved words](../reference/spot-toml.md#reserved-words).

## Next

- [Ask for details in a form](forms.md) asks people for an input that has no default.
- [Talk to other spots](../connect/other-spots.md) runs an action of another spot.
