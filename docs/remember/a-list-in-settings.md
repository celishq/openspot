# Keep a list in Settings

Your spot may keep a list that people manage, such as the senders that may reach it. An `[item]` setting shows that list
on your spot's page in Settings, with + and − under it.

Senders keeps a name on each line of a file, and declares the list with an action of the same name.

`senders.spot/spot.toml`:

```toml
title = "Senders"
icon = "paperplane"

[settings]
senders = { type = "[item]", title = "Senders", description = "Each sender may send you alerts." }

[actions.senders]

[actions.add]

[actions.remove]
```

`senders.spot/senders.sh`:

```sh
#!/bin/sh
in=$(cat)
file="$OPENSPOT_DATA/senders"
touch "$file"
case "$1" in
  senders)
    printf 'box=list\nrole=list\nnew=add\n\n'
    printf 'button=add\ntitle=Add a Sender…\nscope=spot\n\n'
    printf 'button=remove\ntitle=Remove\nshortcut=cmd+backspace\nscope=item\nconfirm=Removing the sender.\n\n'
    while read -r name; do printf 'item=%s\nparent=list\ntitle=%s\nicon=paperplane\n\n' "$name" "$name"; done < "$file"
    ;;
  add)
    { cat "$file"; echo "Sender $(($(wc -l < "$file") + 1))"; } > "$file.new"
    mv "$file.new" "$file"
    ;;
  remove)
    name=$(printf '%s\n' "$in" | sed -n 's/^input\.openspot\.item=//p')
    grep -vx "$name" "$file" > "$file.new"
    mv "$file.new" "$file"
    ;;
esac
```

Openspot runs `senders` when people open the page, and again after each change. + runs the action that `new` names, which
may ask for a name in a [form](../act/forms.md). − or `⌘⌫` runs the button with that shortcut on the selected item, once the
time to undo ends.

The actions have no `title` in `spot.toml`, since an action with one is also a command of the search.

## See also

- [`[item]`](../reference/spot-toml.md#settings) has every rule of these rows.
- [Settings people choose](settings.md) declares the other types of setting.
