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

```text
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

`show` prints one block for each row:

```ini
item=Report.pdf
title=Report.pdf
detail=Nov 22
icon=doc
data.path=/Users/you/Downloads/Report.pdf
```

`data.path` is the row's own key, since it starts with `data.`. Openspot keeps it and sends it back when you press the
row:

```ini
input.openspot.item=Report.pdf
input.openspot.item.data.path=/Users/you/Downloads/Report.pdf
```

That way the script doesn't have to look the file up again. Add as many `data.` keys as you need. Nothing else of the
row comes back: its title is only for display.

A file name is data, and data can hold a new line that would break the block. [Lines](../reference/protocol.md#lines)
shows how to print any value safely.

### Buttons on a row

A `button` block is something you do to the selected row. Its id is the action Openspot runs: press `⌘O` and Openspot
runs `downloads.sh reveal`, with the same lines on stdin as a press. A button runs only an action that `[actions]`
declares, and an action with no inputs is one line, such as `[actions.reveal]`. `press` needs no line.

Each button shows in the row's `⌘K` menu, with its `title` and its `shortcut`. Return runs `press`, since the row has no `action=`.

### Close or stay

After a press, the panel closes. That's right for Open and Show in Finder, since you leave for another app.

Move to Trash has `close=false`, so the panel stays open. Openspot runs `downloads.sh show` again, and the file is
gone from the list.

### The keys of a row

| Key      | Is                                                              |
| -------- | --------------------------------------------------------------- |
| `item`   | The row's id, which comes back as `input.openspot.item`.              |
| `title`  | The first line, the id if you leave it out.                     |
| `detail` | The line under the title.                                       |
| `icon`   | An SF Symbol or an emoji.                                       |
| `color`  | A dot on the icon: `good`, `warn` or `bad`.                     |
| `close`  | `false` keeps the panel open after a press.                     |
| `data.<key>` | The row's own, which comes back as `input.openspot.item.data.<key>`. |

## Open another list

A row can open a list of its own, such as the days of one month. Give the row an `action` that opens the page, such as
`action=route push apple`.

`fruit.spot/spot.toml`:

```toml
main = "fruit.sh"
title = "Fruit"
icon = "leaf"
```

`fruit.spot/fruit.sh`:

```text
#!/bin/sh
route=$(sed -n 's/^input.openspot.route=//p')
case "$route" in
  '') printf 'item=apple\ntitle=Apple\naction=route push apple\n\nitem=pear\ntitle=Pear\naction=route push pear\n' ;;
  apple) printf 'item=color\ntitle=Color\ndetail=Red\n' ;;
  pear) printf 'item=color\ntitle=Color\ndetail=Green\n' ;;
esac
```

Press Apple, and a new list slides in with one row: Color, Red. Press `⌘[` to go back.

Openspot runs `fruit.sh show` for each page, with the page on stdin as `input.openspot.route`. The first list has no route. Any
route opens.

## Next

- [Lay out a sheet](a-layout.md) puts other things around the list.
- [Run an action by name](../act/actions.md) runs a button from the panel's search.
