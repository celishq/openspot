# A list you can press

You'll build Downloads: your ten newest downloads. Press a row to open the file, press `⌘O` to show it in Finder, or
press `⌘⌫` to move it to the Trash and keep the list open.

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

Open Downloads, and you see a row for each file, with the day you got it under its name. Type to search the rows.

## How it works

`show` prints one `item` block for each row. `data.path` is the row's own key, since it starts with `data.`. Openspot
keeps it and sends it back when you press the row, so the script needn't look the file up again:

```ini
input.openspot.item=Report.pdf
input.openspot.item.data.path=/Users/you/Downloads/Report.pdf
```

Nothing else of the row comes back: its title is only for display. [Items](../reference/blocks.md#items) lists every
key of a row. A file name is data, and data can hold a new line that breaks the block; [Lines](../reference/protocol.md#lines)
shows how to print any value safely.

A `button` is something you do to the selected row. `⌘O` runs `downloads.sh reveal`, the action of its id, with the
same stdin as a press. It shows in the row's `⌘K` menu with its `title` and `shortcut`. Return runs `press`, since the
row has no `action=`.

After a press, the panel closes, which suits Open and Show in Finder. Move to Trash has `close=false`, so the panel
stays open, Openspot runs `show` again, and the file is gone from the list.

## Open another list

A row can open a list of its own, such as the days of one month. Give it an `action` that pushes the page, such as
`action=route push apple`.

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

Press Apple, and a new list slides in with one row: Color, Red. `⌘[` goes back. Openspot runs `show` for each page,
with the page as `input.openspot.route`. The first list has no route, and any route opens.

## Next

- [Lay out a sheet](a-layout.md) puts other things around the list.
- [Run an action by name](../act/actions.md) runs a button from the panel's search.
