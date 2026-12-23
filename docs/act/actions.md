# Run an action by name

An action is something your spot does by name, such as Drink a glass. People run it from the panel's search or a button,
and an agent or another spot can run it too, with inputs, and get its outputs back.

Water counts the glasses of water you drink. Type `drink` in the panel and press Return, and it counts one more.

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

People find the action by its `title`, and agents also read its `detail`. Its id, `drink`, is the word your program gets,
each input comes on stdin, such as `input.glasses=1`, and the outputs go in an
[`out=` block](../reference/protocol.md#the-answer). [`[actions.<id>]`](../reference/spot-toml.md#actionsid) lists every
key.

With no other sheet to show, Water's card runs the action when people press it; see
[A spot with no sheet](../reference/spot-toml.md#a-spot-with-no-sheet).

## Run it from somewhere else

- On your own sheet, a `button=drink` runs it, and so does an item with `action=drink`.
- In Terminal, you or an agent run `openspot spot run water drink glasses=2`.
- Another spot [binds Water](../connect/other-spots.md) and runs `openspot run water.drink glasses=2`.
- People record a shortcut for it in your spot's Settings.

A call that lacks a `required` input with no `default` fails. To ask people for a value, print a [form](forms.md).

## Show what it would do first

Give an act that can't be undone a page that says what it will do, with a button that does it. Reset water removes every
glass, so its item opens a page first:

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
plan() { printf 'frame=\n\ntext=plan\nvalue=Removes %s glasses\n' "$(wc -l < "$log" | tr -d ' ')"; }
case "$1" in
  show)
    if [ "$(value openspot.route)" = reset ]; then
      plan
      printf '\nbutton=reset\ntitle=Reset water\n'
    else
      printf 'item=reset\ntitle=Reset water\naction=route push reset\n'
    fi
    ;;
  reset)
    if [ "$(value openspot.dry-run)" = true ]; then plan; else rm -f "$log"; fi
    ;;
esac
```

`"openspot.sheet.open" = true` gives the spot a sheet, and `reset` has no `title`, since Return on the card or in the
search runs a titled action at once. An agent doesn't see the page, so `dry-run = true` lets it run the action as a read
first; see [Dry-run](../reference/spot-toml.md#dry-run).

## Let people undo it

When people may press an act by mistake, give it `confirm`. A press shows a toast of its words and waits, and a click on
the toast undoes the press:

```toml
[actions.reset]
title = "Reset water"
confirm = "Resetting the glasses."
```

[Confirm](../reference/spot-toml.md#confirm) says how long the toast waits.

## Do long work

A run may take 60 seconds with no block. For longer work, start it with `&`: the run ends, your card shows as active, and
`⌘K` gets Stop. To show how far the work is, have it print `progress`, from 0 to 1, on
[the head](../reference/blocks.md#the-head), and set `active` there yourself for a thing that is on with no program, such as a
timer. [How a run ends](../reference/protocol.md#how-a-run-ends) has the rules.

## Add an action to every card

To put an action in the `⌘K` menu of other spots' cards, give it `offers = ["actions"]`:

```toml
[actions.star]
title = "Star"
offers = ["actions"]
```

A press calls `star` with the card's spot id as `input.openspot.item=`.
[An action on other cards](../reference/spot-toml.md#an-action-on-other-cards) says how to choose the cards.

## See also

- [Ask for details in a form](forms.md) asks people for an input that has no default.
- [Let people add actions](add-actions.md) gives your spot actions that people make.
- [Talk to other spots](../connect/other-spots.md) runs an action of another spot.
