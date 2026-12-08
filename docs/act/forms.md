# Ask for details in a form

Notes asks you for the text of a note in a form, before it adds the note.

Your spot gets a form in one of two ways. When you declare the inputs of an action in `spot.toml`, Openspot draws the
form for you. When the form depends on an item, such as Rename on a file, your script prints it.

## Ask before an action runs

Use this when an action can't run without a value. Declare each value as an input of the action:

```toml
main = "notes.sh"
title = "Notes"
icon = "note.text"

[actions.add]
title = "Add note"
icon = "plus"
inputs.note = { type = "text", required = true, description = "What to note" }
inputs.list = { type = "choice", options = ["work", "home"] }
inputs.urgent = "bool"
```

```sh
#!/bin/sh
case "$1" in
  add)
    input=$(cat)
    note=$(printf '%s\n' "$input" | sed -n 's/^input.note=//p')
    list=$(printf '%s\n' "$input" | sed -n 's/^input.list=//p')
    urgent=$(printf '%s\n' "$input" | sed -n 's/^input.urgent=//p')
    printf '%s\t%s\t%s\n' "$list" "$urgent" "$note" >> "$OPENSPOT_DATA/notes.tsv"
    ;;
esac
```

`note` is `required` and has no `default`, so Add note opens a form with a row for each input. While Note is empty,
Return asks people to fill it in. When they save the form, Openspot runs `notes.sh add` and sends each value on stdin,
such as `input.note=Call the bank`. stdin can be read only once, so the script keeps it in `input`.

## Choose the row of each input

The type of each input decides its row in the form, such as a switch for a `bool` or a menu of its `options` for a
`choice`. So Add note's three inputs get three different rows. [Fields](../reference/blocks.md#fields) gives the row of each type, and
[An input](../reference/spot-toml.md#an-input) every key of an input, such as `description`.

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
