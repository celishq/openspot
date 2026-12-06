# A list you can press

You'll build Downloads, a list of your ten newest downloads. Press an item to open the file. Press `⌘O` to show it in
Finder, or `⌘⌫` to move it to the Trash and keep the list open.

## The spot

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

Open Downloads, and you see an item for each file, with the day you got it under its name. Type to search the items.

## How it works

`show` prints one `item` block for each item. A key that starts with `data.`, such as `data.path`, is the item's own.
Openspot sends it back when you press the item, so the script doesn't look up the file again:

```ini
input.openspot.item=Report.pdf
input.openspot.item.data.path=/Users/you/Downloads/Report.pdf
```

Nothing else of the item comes back; its title is only for display. [Items](../reference/blocks.md#items) lists every
key of an item. A file name can hold a new line, which breaks the block; [Lines](../reference/protocol.md#lines) shows
how to print any value safely.

A `button` acts on the selected item and shows in its `⌘K` menu with its `title` and `shortcut`. `⌘O` runs `downloads.sh reveal`, the action of the
button's id, with the same stdin as a press. Return runs `press`, since the item has no `action=`.

After a press, the panel closes. Move to Trash has `close=false`, so the panel stays open, Openspot runs `show` again,
and the file is gone.

## Open another list

To let an item open a list of its own, give it an `action` that pushes the sheet, such as `action=route push apple`.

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

Press Apple, and a new list slides in with one item: Color, Red. Press `⌘[` to go back. Openspot runs `show` for each
sheet, with the sheet as `input.openspot.route`. The first list has an empty route, and any name can be a route.

## Next

- [Lay out a sheet](a-layout.md) puts other things around the list.
- [Run an action by name](../act/actions.md) runs a button from the panel's search.
