# Show a list

A list is the sheet most spots show: a row for each file, task or message. People search it, move through it with
the arrow keys, and press a row to act on it. Your spot prints the rows, and Openspot draws, searches and selects them.

The examples on this page come from Downloads, a spot that lists your ten newest downloads. Press one to open it, `⌘O`
to show it in Finder, or `⌘⌫` to move it to the Trash.

## Print the items

Use a list when your spot shows several things of one kind, such as files.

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
case "$1" in
  show)
    cd "$HOME/Downloads" || exit 0
    ls -t | head -n 10 | while read -r name; do
      printf 'item=%s\ntitle=%s\ndetail=%s\nicon=doc\ndata.path=%s\n\n' \
        "$name" "$name" "$(stat -f %Sm -t '%b %e' "$name")" "$PWD/$name"
    done
    printf 'button=reveal\ntitle=Show in Finder\nicon=folder\nshortcut=cmd+o\n\n'
    printf 'button=trash\ntitle=Move to Trash\nicon=trash\nshortcut=cmd+backspace\nclose=false\n'
    ;;
  press)
    open "$(sed -n 's/^input.openspot.item.data.path=//p')"
    ;;
  reveal)
    open -R "$(sed -n 's/^input.openspot.item.data.path=//p')"
    ;;
  trash)
    mv "$(sed -n 's/^input.openspot.item.data.path=//p')" "$HOME/.Trash/"
    ;;
esac
```

![The Downloads sheet: an item for each new file, such as Invoice-1042.pdf with Dec 4 under it](../images/downloads-list.png)

`show` prints one `item` block for each file. Its `title` is the file's name, and its `detail`, the day you got it,
shows under the name. People type to search the items. [Items](../reference/blocks.md#items) lists every key of an
item.

To print a value that may hold a new line, such as a file name, see [Lines](../reference/protocol.md#lines).

## Know which item was pressed

Downloads opens the file people press, so its `press` must know which one. When people press an item, Openspot runs
`press` and sends the item's id on stdin. A key that starts with `data.`, such as `data.path`, is the item's own, and it
comes back too:

```ini
input.openspot.item=Report.pdf
input.openspot.item.data.path=/Users/you/Downloads/Report.pdf
```

With it, the script doesn't look up the file again. [Selected blocks](../reference/blocks.md#selected-blocks) says
what a press sends back.

## Add an action to each item

Use a button when an item has more than one thing to do, such as Show in Finder. Print it after the items:

```ini
button=reveal
title=Show in Finder
icon=folder
shortcut=cmd+o
```

The button acts on the selected item. It shows in the item's `⌘K` menu with its `title` and `shortcut`. When people
press `⌘O`, Openspot runs `downloads.sh reveal`, the action of the button's id, with the same stdin as a press.
Return still runs `press`, since the item has no `action=`. [Buttons](../reference/blocks.md#buttons) lists every key
of a button.

## Keep the panel open

After a press, the panel closes. That's in the way when people trash several downloads in a row. To keep it open,
give the button `close=false`:

```ini
button=trash
title=Move to Trash
close=false
```

After Move to Trash, the panel stays open, and the file is gone from the list. [Items](../reference/blocks.md#items)
says what runs after such a press.

## Open another list

Use this when an item holds a list of its own, such as the details of a fruit. Give the item an `action` that pushes a
sheet, such as `action=route push apple`.

`fruit.spot/spot.toml`:

```toml
main = "fruit.sh"
title = "Fruit"
icon = "leaf"
```

`fruit.spot/fruit.sh`:

```sh
#!/bin/sh
route=$(sed -n 's/^input.openspot.route=//p')
case "$route" in
  '') printf 'item=apple\ntitle=Apple\naction=route push apple\n\nitem=pear\ntitle=Pear\naction=route push pear\n' ;;
  apple) printf 'item=color\ntitle=Color\ndetail=Red\n' ;;
  pear) printf 'item=color\ntitle=Color\ndetail=Green\n' ;;
esac
```

![The Fruit sheet: two items, Apple and Pear](../images/fruit-list.png)

When people press Apple, a new list slides in with one item: Color, Red. To go back, they press `⌘[`.

Openspot runs `show` for each sheet, with the sheet's route as `input.openspot.route`.
[route push](../reference/commands-show.md#route-push) says what a route can be.

## See also

- [Lay out a sheet](a-layout.md) puts other blocks around the list.
- [Run an action by name](../act/actions.md) runs a button from the panel's search.
- [Ask for details in a form](../act/forms.md) asks for what an action needs.
