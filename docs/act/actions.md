# Run an action by name

An action is something your spot does by name, such as Add note or Drink a glass. People run it from the panel's search
or with a button, and an agent or another spot can run it too, give it inputs, and get its outputs back.

The examples on this page come from Water, a spot that counts the glasses of water you drink. Type `drink` in the panel
and press Return, and it counts one more. Each section shows only the lines it adds, and
[the whole spots](#the-whole-spots) are at the end.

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

When people press Return on Drink a glass, Openspot runs `water.sh drink`. People find the action by its `title`, and
agents also read its `detail`. Its id, `drink`, is the word your program gets.
[`[actions.<id>]`](../reference/spot-toml.md#actionsid) lists every key.

## Take inputs and give outputs

`drink` takes one input, `glasses`, and gives one output, `total`. Each input comes on stdin as `input.<name>=`. Nobody
typed a number here, so `water.sh` gets the `default`, `input.glasses=1`. [Types](../reference/spot-toml.md#types) lists
every type.

The script reads the input with `value`, from the [shell helper](../reference/protocol.md#the-shell-helper), and gives its
outputs in an [`out=` block](../reference/protocol.md#the-answer), such as `total=3`:

```sh part
value glasses >> "$log"
printf 'out=\ntotal=%s\n' "$(awk '{ sum += $1 } END { print sum }' "$log")"
```

A call that lacks a `required` input with no `default` fails, so to ask people for a value, print a [form](forms.md). An input of type
`[file]` takes files; see [How it takes it](../connect/attachments.md#how-it-takes-it).

## Run it from your sheet

A button runs the action of its id, so this one, on Water's own sheet, runs Drink a glass:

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

Use this for an act that can't be undone, such as `rm`. Give it a page that says what the act will do, with a button
that does it. Reset water removes every glass, so its item opens a page with `action=route push reset`, and the script
prints the page when `input.openspot.route` is `reset`:

```sh part
if [ "$(value openspot.route)" = reset ]; then
  cat <<EOF
frame=

text=plan
value=Removes $(wc -l < "$log" | tr -d ' ') glasses

button=reset
title=Reset water
EOF
else
  printf 'item=reset\ntitle=Reset water\naction=route push reset\n'
fi
```

People see Removes 3 glasses, and Return on Reset water removes them. Two lines of its `spot.toml` keep the page first.
`"openspot.sheet.open" = true` gives the spot a sheet, and `reset` has no `title`, since Return on the card or in the
search runs a titled action at once.

An agent doesn't see the page, so give the action `dry-run = true` as well. Then an agent can run it as a read first;
see [Dry-run](../reference/spot-toml.md#dry-run).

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

## Let people add actions

The actions of `spot.toml` are the ones your spot starts with. While it runs, your spot adds more with
[`openspot action add`](../reference/commands-keep.md#action-add), such as one for each size of glass. People then give
each one its own shortcut.

To let people manage them in your spot's Settings, name one action that changes the others:

```toml
[actions.small]
title = "Drink a small glass"
icon = "cup.and.saucer"
value = "200"

[actions.size]
title = "New Glass…"
changes = true
```

In Settings, people rename or remove each action that has a `value` and each action your spot adds. A click on its icon
runs `water.sh size` with the action's id as `input.openspot.item=` and its value as `input.openspot.value=`, and
New Glass… runs it with neither. Your script asks for the size and keeps it as the action's value:

```sh norun
openspot action add "$id" --title "$title" --icon drop --value "$size"
```

Then Openspot runs `water.sh <id>` for each press, with the value as `input.openspot.value=`. `openspot setting change "key.$id"` asks people for its shortcut.

People can give one shortcut to several actions of your spot that have a `value`, such as each size of glass. These actions
take turns. A press runs `water.sh` once, with the id of the first one and each value as its own `input.openspot.value=`
line, in the order of Settings. Your script picks the next value. An action with `confirm` never takes turns.

## The whole spots

<details>
<summary>Water</summary>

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
. "$OPENSPOT_SH"
log="$OPENSPOT_DATA/glasses"
case "$1" in
  drink)
    value glasses >> "$log"
    printf 'out=\ntotal=%s\n' "$(awk '{ sum += $1 } END { print sum }' "$log")"
    ;;
esac
```

</details>

<details>
<summary>Reset water</summary>

`water.spot/spot.toml`:

```toml
main = "water.sh"
title = "Water"
icon = "drop"

[on]
"openspot.sheet.open" = true

[actions.reset]
dry-run = true
```

`water.spot/water.sh`:

```sh
#!/bin/sh
. "$OPENSPOT_SH"
log="$OPENSPOT_DATA/glasses"
case "$1" in
  show)
    if [ "$(value openspot.route)" = reset ]; then
      cat <<EOF
frame=

text=plan
value=Removes $(wc -l < "$log" | tr -d ' ') glasses

button=reset
title=Reset water
EOF
    else
      printf 'item=reset\ntitle=Reset water\naction=route push reset\n'
    fi
    ;;
  reset)
    if [ "$(value openspot.dry-run)" = true ]; then
      printf 'frame=\n\ntext=plan\nvalue=Removes %s glasses\n' "$(wc -l < "$log" | tr -d ' ')"
    else
      rm -f "$log"
    fi
    ;;
esac
```

</details>

## See also

- [Ask for details in a form](forms.md) asks people for an input that has no default.
- [Talk to other spots](../connect/other-spots.md) runs an action of another spot.
- [spot.toml](../reference/spot-toml.md#actionsid) has every key of an action.
