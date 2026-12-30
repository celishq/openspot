# Show a list

A list is the sheet most spots show: an item for each file, task or message. Your spot prints the items, and Openspot
draws them, searches them and sends you the one people press.

Downloads lists your ten newest downloads. Press one to open it, `⌘O` to show it in Finder, or `⌘⌫` to move it to the
Trash.

`downloads.spot/spot.toml`:

```toml
main = "downloads.sh"
title = "Downloads"
icon = "arrow.down.circle"

[actions.reveal]
[actions.trash]
```

`downloads.spot/downloads.sh`:

```sh
#!/bin/sh
. "$OPENSPOT_SH"
case "$1" in
  show)
    cd "$HOME/Downloads" || exit 0
    ls -t | head -n 10 | while read -r name; do
      cat <<EOF
item=$name
title=$name
detail=$(stat -f %Sm -t '%b %e' "$name")
icon=doc
data.path=$PWD/$name

EOF
    done
    cat <<EOF
button=reveal
title=Show in Finder
icon=folder
shortcut=cmd+o

button=trash
title=Move to Trash
icon=trash
shortcut=cmd+backspace
close=false
EOF
    ;;
  press)
    open "$(value openspot.item.data.path)"
    ;;
  reveal)
    open -R "$(value openspot.item.data.path)"
    ;;
  trash)
    mv "$(value openspot.item.data.path)" "$HOME/.Trash/"
    ;;
esac
```

![The Downloads sheet: an item for each new file, such as Invoice-1042.pdf with Dec 4 under it](../images/downloads-list.png)

[Items](../reference/blocks.md#items) lists every key of an item. When a value may hold a new line, print it as
[Lines](../reference/protocol.md#lines) says.

## Know which item was pressed

When people press an item, Openspot runs `press` with the item's id on stdin. A key that starts with `data.` is your own,
and it comes back too, so the script doesn't look up the file again:

```ini
input.openspot.item=Report.pdf
input.openspot.item.data.path=/Users/you/Downloads/Report.pdf
```

`value`, from the [shell helper](../reference/protocol.md#the-shell-helper), reads one of these lines.

## Add an action to each item

A button after the items acts on the selected one. It shows in the item's `⌘K` menu, and its press or its `shortcut` runs
the action of its id, such as `downloads.sh reveal`, with the same stdin as a press.
[Buttons](../reference/blocks.md#buttons) lists every key of a button.

## Keep the panel open

A press closes the panel, which is in the way when people trash several downloads in a row. With `close=false`, as on Move
to Trash, the panel stays open, and Openspot runs `show` again, so the file is gone from the list.

## Open another list

When an item holds a list of its own, give it an `action` that pushes a sheet. Openspot runs `show` for each sheet, with
its route as `input.openspot.route`:

`fruit.spot/spot.toml`:

```toml
main = "fruit.sh"
title = "Fruit"
icon = "leaf"
```

`fruit.spot/fruit.sh`:

```sh
#!/bin/sh
. "$OPENSPOT_SH"
case "$(value openspot.route)" in
  '')
    cat <<EOF
item=apple
title=Apple
action=route push apple

item=pear
title=Pear
action=route push pear
EOF
    ;;
  apple) printf 'item=color\ntitle=Color\ndetail=Red\n' ;;
  pear) printf 'item=color\ntitle=Color\ndetail=Green\n' ;;
esac
```

![The Fruit sheet: two items, Apple and Pear](../images/fruit-list.png)

When people press Apple, a list with one item slides in: Color, Red. `⌘[` goes back.
[route push](../reference/commands-show.md#route-push) says what a route can be.

## Load more as people scroll

To print a long list in parts, add `"openspot.sheet.more" = true` to `[on]`. Near the end of the list, Openspot runs that
word with the id of the last item that isn't pinned as `input.openspot.after`, and your spot prints the next items.

Openspot's own search sees only the items it has loaded, so your spot must search its items itself. Add
`"openspot.sheet.text" = true` too, or `openspot check` fails. Openspot runs that word with the text as `input.openspot.value`,
and the frame your spot prints takes the place of your sheet until people change the text. During a search,
`openspot.sheet.more` has the text as well. [Events](../reference/protocol.md#events) lists both.

## Show columns

To let people compare items, such as orders by their total, name columns on the list and give each item its text for them:

```ini
frame=

box=orders
role=list
column.id=Order
column.customer=Customer
column.status=Status
column.total=Total
numbers=total
sort=-total

item=1042
parent=orders
title=#1042 · Alice Moore
detail=Paid
data.id=#1042
data.customer=Alice Moore
data.status=Paid
data.total=$90.00
```

In a float or a browser, the list is a table. On the panel there's no room for one, so each item shows its title, its detail and
its first number.

`sort` says how your spot sorted the items. With it, people press a title to sort by that column, and Openspot runs `show`
again with `input.openspot.sort`, such as `total`, or `-total` for the largest first. A list that loads more or searches gets the
same input there. [A list with columns](../reference/blocks.md#a-list-with-columns) has the rules, and the
[Orders](https://github.com/celishq/openspot/tree/main/examples/orders.spot) example does all of it.

## See also

- [Lay out a sheet](a-layout.md) puts other blocks around the list.
- [Run an action by name](../act/actions.md) runs an action from the panel's search.
- [Ask for details in a form](../act/forms.md) asks for what an action needs.
