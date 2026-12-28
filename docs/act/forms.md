# Ask for details in a form

Some actions can't run without a value from people, such as the text of a new note. A form asks for it before the action
runs.

Notes asks for the text of a note, then adds it.

`notes.spot/spot.toml`:

```toml
main = "notes.sh"
title = "Notes"
icon = "note.text"

[actions.add]
title = "Add note"
icon = "plus"
close = false
inputs.note = { type = "text", description = "What to note" }
inputs.urgent = "bool"
```

`notes.spot/notes.sh`:

```sh
#!/bin/sh
. "$OPENSPOT_SH"
case "$1" in
  add)
    if [ -z "$(value note)" ]; then
      printf 'form=add\ntitle=Add note\n\nfield=note\ntitle=Note\nplaceholder=What to note\nrequired=true\n\nfield=urgent\ntype=bool\ntitle=Urgent\n'
      exit 0
    fi
    printf '%s\t%s\n' "$(value urgent)" "$(value note)" >> "$OPENSPOT_DATA/notes.tsv"
    ;;
esac
```

A press on Add note gives no note, so the script prints the form. Return moves from Note to Urgent, and `⌘` Return
saves. Openspot then runs `notes.sh add` again with each value on stdin, such as `input.note=Call the bank`.

A press closes the panel at once, so an action that can print a form needs `close = false`. Without it, the panel stays
closed, and a toast says what to add.

The `type` of a field decides how it looks, such as a switch for a `bool` or a menu for a `choice`.
[Fields](../reference/blocks.md#fields) lists each type and key.

Mark an input `required` in `spot.toml` only when every caller must give it, such as another spot or an agent. A press that
lacks one never reaches your script, so it can't print the form.

## Ask from an item

An item's action, such as Rename on a file, can print a form too. The save sends the item as `input.openspot.item` beside
the values:

```ini
form=rename
title=Rename

field=name
title=Name
value=Home
required=true
```

If `rename` itself prints the form, look for `input.name`: only the run that saves the form has it.

A form takes the place of the list. To slide it in as a sheet of its own, give the item `action=route push rename`, and
print the form when `input.openspot.route` is `rename`; see [Open another list](../show/a-list.md#open-another-list).

## Reject a value

`required` catches an empty field, but not a wrong value, such as a name that's taken. To reject a value, print `error=`
and a message. The form stays open and shows it:

```ini
error=Another file has this name.
```

A saved form can also answer with another form. To fill the first one again after that, keep what people typed, such as in
`$OPENSPOT_DATA`.

## Name the button

To give Save other words, print a [`button`](../reference/blocks.md#buttons) with the id of the form's action. To say what a
slow save does, set `wait` on [the head](../reference/blocks.md#the-head):

```ini
form=copy
title=Send alerts as CI
wait=Copying the command

field=command
title=Command

button=copy
title=Copy Command
```

To close the panel as the form is sent, such as before a paste, add `close=true` to the button.

## Act on each change

A field doesn't need a form. In a `frame=`, such as a volume slider on your card, a field runs its action as people type or
drag, with the new value as `input.openspot.value`; see [Fields](../reference/blocks.md#fields).

## See also

- [Run an action by name](actions.md) declares an action and its inputs.
- [Settings people choose](../remember/settings.md) keeps a value from one run to the next.
