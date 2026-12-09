# Run an action by name

An action is something your spot does by name, such as Add note or Drink a glass. People run it from the panel's search
or with a button, and an agent or another spot can run it too, give it inputs, and get its outputs back.

The examples on this page come from Water, a spot that counts the glasses of water you drink. Type `drink` in the panel
and press Return, and it counts one more.

## Declare an action

Use an action for each thing your spot does that people or other spots ask for. Declare `drink` in `spot.toml`:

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

When people press Return on Drink a glass, Openspot runs `water.sh drink`. People find the action by its `title`, and
agents also read its `detail`. Its id, `drink`, is the word your program gets.
[`[actions.<id>]`](../reference/spot-toml.md#actionsid) lists every key.

## Take inputs and give outputs

`drink` takes one input, `glasses`, and gives one output, `total`. Each input comes on stdin as `input.<name>=`. Nobody
typed a number here, so `water.sh` gets the `default`, `input.glasses=1`. [Types](../reference/spot-toml.md#types) lists
every type.

Your script gives its outputs in an [`out=` block](../reference/protocol.md#the-answer), such as `total=3`.

When an input is `required` and has no `default`, Openspot asks people for it in a [form](forms.md). An input of type
`[file]` takes files; see [How it takes it](../connect/attachments.md#how-it-takes-it).

## Run it from your sheet

Typing `drink` works from anywhere. On Water's own sheet, a button is quicker. A button runs the action of its id, so
this one runs Drink a glass:

```ini
button=drink
title=Drink a glass
```

An item runs the action of its `action=`. [Buttons](../reference/blocks.md#buttons) lists every key of a
button.

## Run it by name

You or an agent can run an action from Terminal, with each input as `<name>=<value>`:

```sh
openspot spot run water drink glasses=2
```

After the first glass, it prints `out=` and `total=3`. Another spot binds Water and runs
`openspot run water.drink glasses=2 --out total`; see [Talk to other spots](../connect/other-spots.md).

[How a command ends](../reference/commands.md#how-a-command-ends) gives each way a call can end.

## Show what it would do first

Use a dry-run for an act that can't be undone, such as `rm`. Reset water removes every glass, so it runs first as a
read:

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

When people press Return on Reset water, Openspot runs `water.sh reset` with `input.openspot.dry-run=true`. People see
Removes 3 glasses. To reset for real, they press Return again. [Dry-run](../reference/spot-toml.md#dry-run) says how an
agent asks for it.

## Let people undo it

Use `confirm` for an act that people may press by mistake and that has no dry-run. A press shows a toast of its words
and waits. When people click the toast, the press is undone. Otherwise the action runs:

```toml
[actions.reset]
title = "Reset water"
confirm = "Resetting the glasses."
```

[Confirm](../reference/spot-toml.md#confirm) says how long the toast waits.

## Work for minutes

To run a long job, such as an agent that writes a summary, print `end=0` at once, then work, then print the result.
You don't need to [keep your spot running](../further/serving.md) for this. Recap is a spot that asks an agent to sum
up your notes:

```toml
main = "recap.sh"
title = "Recap"
icon = "text.badge.star"

[actions.recap]
title = "Sum up my notes"
```

```sh norun
#!/bin/sh
. "$OPENSPOT_SH"
case "$1" in
  recap)
    printf 'out=\n\n---\nend=0\n---\n'
    claude -p "Sum up these notes in three lines." <"$OPENSPOT_DATA/notes.txt" >"$OPENSPOT_DATA/recap.txt" 2>>"$OPENSPOT_DATA/agent.log"
    printf 'frame=\ntitle=Recap\n\ntext=recap\n'
    openspot_kv value "$(cat "$OPENSPOT_DATA/recap.txt")"
    printf -- '---\n'
    ;;
esac
```

`end=0` ends the call, so you and the caller go on at once. The agent runs in the foreground, so your script lives until
the agent ends, and its last frame then updates Recap's card. The card shows that Recap runs until then. Each press
starts one more run. [How a call ends](../reference/protocol.md#how-a-call-ends) says when Openspot stops one.

## Run it from the card

Water with only Drink a glass has no sheet, so when people press its card, it counts a glass.
[A spot with no sheet](../reference/spot-toml.md#a-spot-with-no-sheet) says when a spot gets one.

To give each action a shortcut, people press `⌘,` on the card and record one in the spot's Settings.

## See also

- [Ask for details in a form](forms.md) asks people for an input that has no default.
- [Talk to other spots](../connect/other-spots.md) runs an action of another spot.
- [spot.toml](../reference/spot-toml.md#actionsid) has every key of an action.
