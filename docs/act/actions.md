# Run an action by name

An action is a call that waits for its answer. It takes typed inputs, gives typed outputs, and exactly one spot answers
it. You'll build Water: type `drink` in the panel, press Return, and Openspot counts one more glass.

## The spot

`water.spot/spot.toml`:

```toml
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

```sh
#!/bin/sh
log="$OPENSPOT_DATA/glasses"
case "$1" in
  drink)
    sed -n 's/^input.glasses=//p' >> "$log"
    printf 'out=\ntotal=%s\n' "$(awk '{ sum += $1 } END { print sum }' "$log")"
    ;;
esac
```

Type `drink` in the panel. Drink a glass shows, with its icon and its `detail` under it. Press Return, and Water keeps
one more glass.

## How it works

Each `[actions.<id>]` table is one action. People search for its `title`, and its `detail` is the line under it, which
agents read too. Its id, which has no dot, is the word Openspot runs: Return on Drink a glass runs `water.sh drink`.
[`[actions.<id>]`](../reference/spot-toml.md#actionsid) lists every key.

`inputs.glasses` comes on stdin as `input.glasses=1`. Nobody typed a number, so Openspot sent the `default`. It checks
each input against its type first: `glasses=two` fails, and the script doesn't run. `outputs.total` comes back in the
`out=` block, which is data and draws nothing. `$OPENSPOT_DATA` is the folder where your spot keeps its files.

An action is an act: it may change the Mac, and the Timeline keeps each run.

## Run it from anywhere

The same action runs from each of these, with the same inputs and outputs:

- The panel runs an action with a `title` from its search, from your spot's `⌘K` menu, and from a key people record.
- A button runs the action of its id, so `button=drink` runs Drink a glass. A row runs the action of its `action=`. A
  button, a field, a row and a view run only an action that `[actions]` declares, but `press` needs no table.
- An agent, or you in the terminal, runs `openspot spot run water drink glasses=2`, which prints `out=` and `total=3`.
- Another spot binds Water and runs `openspot run water.drink glasses=2 --out total`; see
  [Talk to other spots](../connect/other-spots.md).

A call ends with its outputs, a failure, or exit code 4 when the person closes what it showed, which is not a failure;
[How a command ends](../reference/commands.md#how-a-command-ends) lists each code. An action may ask the person first,
with a [form](forms.md) or a view. A view ends the call with `spot.send`, and the action's next run answers `out=`.

An input of type `[file]` takes the files people drop on your card or hand on with Tab; see
[How it takes it](../connect/attachments.md#how-it-takes-it).

## Dry-run

Reset water can't be undone, so it shows what it would do first:

```toml
[actions.reset]
title = "Reset water"
icon = "arrow.counterclockwise"
dry-run = true
```

```sh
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

Return on Reset water first runs `water.sh reset` with `input.openspot.dry-run=true`, a read that changes nothing. The
person sees Removes 3 glasses, and Return runs it for real. [Dry-run](../reference/spot-toml.md#dry-run) says when to
give one. An action with no dry-run can still ask with `confirm`: the first Return shows its words, and the second runs
it.

## Where actions show

Water's actions have titles, so Water has no sheet, and a press on its card runs its first action. A spot whose only
answers are titled actions or `search` gets a sheet only when `[on]` names an event or `every`, or `places` holds
`"search"`. Search finds Water too, and `⌘,` on it opens Settings at Water, with a key for each action.

## Next

- [Ask for details in a form](forms.md) asks people for an input that has no default.
- [Talk to other spots](../connect/other-spots.md) runs an action of another spot.
