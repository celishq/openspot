# Run an action by name

Water counts the glasses of water you drink. When you type `drink` in the panel and press Return, it counts one more
glass.

`drink` is an action: a call by name that waits for its answer. It takes typed inputs and gives typed outputs, and
exactly one spot answers it.

People run an action from the panel, and a button or an item of your sheet runs it with a press. An agent or another
spot runs it by name and waits for its outputs. Each way runs the same word of your program.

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

To count a glass, type `drink` in the panel and press Return on Drink a glass. Openspot runs `water.sh drink`, and Water
keeps one more glass. People find the action by its `title`, and agents also read its `detail`. Its id is the word your program gets.
[`[actions.<id>]`](../reference/spot-toml.md#actionsid) lists every key.

## Take inputs and give outputs

`drink` takes one input, `glasses`, and gives one output, `total`. Each input comes on stdin as `input.<name>=`. Nobody
typed a number here, so `water.sh` gets the `default`, `input.glasses=1`. [Types](../reference/spot-toml.md#types) lists
every type.

Your script gives its outputs in an [`out=` block](../reference/protocol.md#the-answer), such as `total=3`.

When an input is `required` and has no `default`, Openspot asks people for it in a [form](forms.md). An input of type
`[file]` takes files; see [How it takes it](../connect/attachments.md#how-it-takes-it).

## Run it from your sheet

People who have Water's sheet open can press Drink a glass there, with no typing. A button runs the action of its id, so
this button runs Drink a glass:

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

## Run it from the card

Water with only Drink a glass has no sheet, so when people press its card, it counts a glass.
[A spot with no sheet](../reference/spot-toml.md#a-spot-with-no-sheet) says when a spot gets one.

To give each action a shortcut, people press `⌘,` on the card and record one in the spot's Settings.

## See also

- [Ask for details in a form](forms.md) asks people for an input that has no default.
- [Talk to other spots](../connect/other-spots.md) runs an action of another spot.
- [spot.toml](../reference/spot-toml.md#actionsid) has every key of an action.
