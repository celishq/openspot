# Ask for details in a form

An action can ask people for details in a form before it answers. You'll build Notes: run Add note, fill in a short form, and
the note is saved to a file.

## The spot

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

Type `add note` and press Return. A form asks for Note, List and Urgent. Fill in Note and press Return, and the note
is saved in `notes.tsv`.

## How it works

`note` is `required` and has no `default`, so Openspot asks with a form, one row per input. A `bool` is a switch, a
`choice` a menu of its `options`, and any other type a field that shows the input's `description` until you type.

Return asks you to fill in Note while it's empty. Then `notes.sh add` gets every value on stdin, such as
`input.note=Call the bank`. stdin can be read only once, so the script keeps it in `input`.

## Ask from an item

Your script can also print a form itself, such as Rename on an item. Print a `form=` block in place of `frame=`, with
the action it submits as its value, then a `field` of the input's type for each input of that action:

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

Return calls `rename` with each value as `input.<id>`, here `input.name` and `input.color`, and the item as
`input.openspot.item`. If `rename` also printed the form, `input.name` tells the two runs apart.
[Fields](../reference/blocks.md#fields) lists every key and type of a field. To reject a value, print `error=` and a
message, and the form stays open to show it. If people close the form, the action ends with exit code 4.

The form takes the place of the list. To open it as a sheet, give the item `action=route push rename`
([Open another list](../show/a-list.md#open-another-list)), and print the form when `input.openspot.route` is `rename`.
Return still calls the form's action, and Esc goes back to the list.

A sent form can answer with another form, such as New type after an Add type… option. To fill the first one again,
keep what people typed, for example in `$OPENSPOT_DATA`.

## Keys and waits

Return acts on the part in focus: it moves on from a field, opens a menu, flips a switch, or saves on Save. `⌘`
Return saves from any part, and Return saves a form of one field. The arrow keys move between parts.

While your script reads what was sent, Save shows a spinner and Saving…. While it prints the form, the pressed item, or
the sheet's foot for a button with no item, shows Loading… after a moment. To name the work instead, set `wait` on the
button or item, such as `wait=Reading the page`.

## Next

- [Run an action by name](actions.md) has every key of an action.
- [Settings people choose](../remember/settings.md) keeps a value from one run to the next.
