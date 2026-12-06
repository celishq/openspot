# Run an action by name

An action is a call that waits for its answer. It takes typed inputs and gives typed outputs, and exactly one spot
answers it. You'll build Water: type `drink` in the panel, press Return, and Openspot counts one more glass.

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

Type `drink` in the panel, and press Return on Drink a glass. Water keeps one more glass.

## How it works

Each `[actions.<id>]` table is one action; see [`[actions.<id>]`](../reference/spot-toml.md#actionsid). People search
for its `title`, and agents also read its `detail`. Its id has no dot, and it's the word Openspot runs: `water.sh drink`.

The script gets `input.glasses=1` on stdin, the `default`, since nobody typed a number. Openspot checks each input
against its type first, so `glasses=two` fails and the script doesn't run. `total` comes back in the `out=` block,
which is data and draws nothing. An action is an act: it may change the Mac, and the Timeline keeps each run.

## Run it from anywhere

- The panel runs an action that has a `title` from its search, its spot's `⌘K` menu, or a shortcut people record.
- A button runs the action of its id, so `button=drink` runs Drink a glass. An item runs the action of its `action=`.
  A button, field, item or view runs only an action that `[actions]` declares, but `press` needs no table.
- You or an agent can run `openspot spot run water drink glasses=2`. It prints `out=` and `total=3`.
- Another spot binds Water and runs `openspot run water.drink glasses=2 --out total`; see
  [Talk to other spots](../connect/other-spots.md).

A call ends with its outputs, a failure, or exit code 4; see [How a command ends](../reference/commands.md#how-a-command-ends).
An action may ask people first, with a [form](forms.md) or a view, which ends the call with `spot.send`. An input of
type `[file]` takes files; see [How it takes it](../connect/attachments.md#how-it-takes-it).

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

Return first runs `water.sh reset` with `input.openspot.dry-run=true`, as a read. People see Removes 3 glasses, and
Return again runs it for real; see [Dry-run](../reference/spot-toml.md#dry-run). Without a dry-run, `confirm` runs the
action after a toast that can undo it; see [Confirm](../reference/spot-toml.md#confirm).

## Where actions show

Water has no sheet, so pressing its card runs its first action. A spot whose only answers are titled actions or
`search` gets a sheet only when `[on]` names an event or `every`, or `places` holds `"search"`. `⌘,` on Water opens its
Settings, with a shortcut for each action.

## Next

- [Ask for details in a form](forms.md) asks people for an input that has no default.
- [Talk to other spots](../connect/other-spots.md) runs an action of another spot.
