# Let people add actions

The actions of `spot.toml` are the ones your spot starts with. While it runs, your spot can add more, such as one for each
size of glass, and people give each one its own shortcut.

Water starts with a small glass, and New Glass… adds another size.

`water.spot/spot.toml`:

```toml
main = "water.sh"
title = "Water"
icon = "drop"

[actions.small]
title = "Drink a small glass"
icon = "cup.and.saucer"
value = "200"

[actions.size]
title = "New Glass…"
changes = true
close = false
inputs.size = "number"
```

`water.spot/water.sh`:

```sh
#!/bin/sh
. "$OPENSPOT_SH"
case "$1" in
  size)
    size=$(value size)
    if [ -z "$size" ]; then
      printf 'form=size\ntitle=New Glass\n\nfield=size\ntype=number\ntitle=Millilitres\nrequired=true\n'
      exit 0
    fi
    id=$(value openspot.item)
    openspot action add "${id:-glass-$size}" --title "Drink $size ml" --icon drop --value "$size"
    ;;
  small | glass-*) value openspot.value >> "$OPENSPOT_DATA/glasses" ;;
esac
```

[`openspot action add`](../reference/commands-keep.md#action-add) adds the action, or changes the one with that id. A press
of it runs `water.sh <id>` with its value as `input.openspot.value=`.

## Let people change them

`changes = true` names the one action that changes the others. In your spot's Settings, people rename or remove each
action that has a `value`, and a click on its icon runs `size` with that action's id as `input.openspot.item=`.
New Glass… runs it with no id.

## Ask for a shortcut

To ask for the shortcut of a new action right away, run:

```sh norun
openspot setting change "key.$id"
```

People can give one shortcut to several of these actions, which then take turns;
[Actions people change](../reference/spot-toml.md#actions-people-change) says what your program gets.

## See also

- [Ask for details in a form](forms.md) shows how a form comes back with its values.
- [Keep a list in Settings](../remember/a-list-in-settings.md) keeps a list that isn't of actions.
