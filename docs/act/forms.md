# Ask for details in a form

Some actions can't run without a value from people, such as the text of a new note or the new name of a file. A form
asks for it before the action runs.

The examples on this page come from Notes, a spot that asks for the text of a note before it adds it.

## Ask before an action runs

Use this when an action can't run without a value. Declare the value as an input of the action, and print a form when
the call didn't give it:

```toml
main = "notes.sh"
title = "Notes"
icon = "note.text"

[actions.add]
title = "Add note"
icon = "plus"
inputs.note = { type = "text", description = "What to note" }
inputs.urgent = "bool"
```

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
saves. While Note is empty, a save asks people to fill it in, since the field is `required`. When they save the form,
Openspot runs `notes.sh add` again and sends each value on stdin, such as `input.note=Call the bank`. The script reads each one with `value`, from the
[shell helper](../reference/protocol.md#the-shell-helper).

Mark an input `required` only when every caller must give it, such as another spot or an agent. A press that lacks a
required input never reaches your script, and Openspot says which input it needs.

## Choose the row of each value

The `type` of each field decides its row in the form, such as a switch for a `bool` or a menu of its options for a
`choice`. So Add note's two fields get two different rows. [Fields](../reference/blocks.md#fields) gives every key of a
field, and [Types](../reference/spot-toml.md#types) each type.

## Ask from an item

Use this when the form depends on what people pressed, such as Rename on a file. Print a `form=` block in place of
`frame=`, with the action that the form submits as its value. Then print a `field` for each input of that action:

```ini
form=rename
title=Rename

field=name
title=Name
value=Home
required=true

field=color
type=choice
title=Color
value=blue

option=blue
parent=color
title=Blue

option=green
parent=color
title=Green
```

When people save the form, Openspot calls `rename`. It sends each value as `input.<id>`, here `input.name` and
`input.color`, and the item as `input.openspot.item`. If `rename` also prints the form, look for `input.name`: only the
run that saves the form has it. [Fields](../reference/blocks.md#fields) lists every key of a field.

## Open the form as a sheet

A form that your script prints takes the place of the list. To open it as a sheet instead, give the item
`action=route push rename`, and print the form when `input.openspot.route` is `rename`. Return still calls the form's
action, and Esc goes back to the list. [Open another list](../show/a-list.md#open-another-list) shows how a route works.

## Reject a value

`required` catches an empty field, but not a wrong value, such as a name that's taken. To reject a value, print `error=`
and a message. The form stays open and shows it:

```ini
error=A name can't be empty
```

## Ask again

A saved form can answer with another form, such as New type after an Add type… option. To fill the first form again
after that, keep what people typed, for example in `$OPENSPOT_DATA`.

## Name Save

Save sends a form, but a form that does something else, such as copy what it shows, can name its own button. Print a
`button` whose id is the form's action, with the words of Save as its `title`:

```ini
form=copy
title=Send alerts as CI

field=command
title=Command
value=curl -d 'title=Hello from curl' https://api.openspot.sh/alerts/7f3c…

button=copy
title=Copy Command
```

The form's button says Copy Command, and `⌘` Return still sends it, here to `copy`.

## Show the wait

While your script works, Save and the pressed item show that it waits. To name the work, set `wait` on the button or
item, such as `wait=Reading the page`. [Items](../reference/blocks.md#items) says what each shows with no `wait`.

## Know when people close it

If people close the form, the action ends; [`[actions.<id>]`](../reference/spot-toml.md#actionsid) says how its caller
learns it.

## See also

- [Run an action by name](actions.md) declares an action and its inputs.
- [Settings people choose](../remember/settings.md) keeps a value from one run to the next.
- [Fields](../reference/blocks.md#fields) gives the keys of a form.
