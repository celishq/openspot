# Ask for details in a form

An action can ask people for details before it runs, such as the text of a new note.

## Declare the inputs

An action names what it needs in `inputs`. Each input has a type, and the type decides the row that the form draws.
Here, a Notes spot has one action, Add note. It asks what to note, which list it goes on, and whether it's urgent.

`notes.spot/spot.toml`:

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

Each input draws its own row:

- `note` is `text`, so the form draws a field. Its `description`, What to note, shows in the field until you type.
- `list` is a `choice`, so the form draws a menu of its `options`.
- `urgent` is a `bool`, so the form draws a switch.

`note` is also `required`, and it has no `default`. Openspot can't run Add note without it, so it asks with a form.

## Read the values

When you save the form, Openspot runs `notes.sh add`. It sends each value on stdin, one line each, such as
`input.note=Call the bank`.

`notes.spot/notes.sh`:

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

stdin can be read only once, so the script keeps it in `input` and reads each value from there.

## Try it

Type `add note`, and press Return. A form asks for Note, List and Urgent.

While Note is empty, Return asks you to fill it in. When you fill it in and press Return, Notes adds a line to
`notes.tsv`.

## Ask from an item

The form so far comes from `spot.toml`. Your script can also print a form itself, such as Rename on an item of a list.

To print one, print a `form=` block in place of `frame=`. Its value is the action that the form submits. Under it,
print a `field` for each input of that action, with the input's type:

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

When you press Return, Openspot calls `rename`. It sends each value as `input.<id>`, here `input.name` and
`input.color`, and the item as `input.openspot.item`. If `rename` also prints the form, look for `input.name`: only the
run that saves the form has it. [Fields](../reference/blocks.md#fields) lists every key and type of a field.

If people close the form, the action ends with exit code 4.

### Reject a value

To reject a value, print `error=` and a message. The form stays open and shows it.

### Open it as a sheet

The form takes the place of the list. To open it as a sheet instead, give the item `action=route push rename`
([Open another list](../show/a-list.md#open-another-list)). Then print the form when `input.openspot.route` is
`rename`. Return still calls the form's action, and Esc goes back to the list.

### Ask again

A form you send can answer with another form, such as New type after an Add type… option. To fill the first form again
after that, keep what people typed, for example in `$OPENSPOT_DATA`.

## Keys and waits

Return acts on the part in focus. It moves on from a field, opens a menu, flips a switch, or saves on Save. To save from
any part, press `⌘` Return. A form of one field saves on Return, and the arrow keys move between parts.

While your script reads what was sent, Save shows a spinner and Saving…. While it prints the form, the pressed item
shows Loading… after a moment. A button with no item shows it in the sheet's foot. To name the work instead, set `wait`
on the button or item, such as `wait=Reading the page`.

## Next

- [Run an action by name](actions.md) has every key of an action.
- [Settings people choose](../remember/settings.md) keeps a value from one run to the next.
