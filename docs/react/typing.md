# Answer as people type

You'll build Hex. Type `0xff` in the panel's search, and an item shows 255 as you type. Type `/hex 255` and press
Return, and a notification says 255 is 0xff.

## Make the spot

`hex.spot/spot.toml`:

```toml
main = "hex.sh"
title = "Hex"
icon = "number"

[on]
search = true
command = ["hex"]
```

`hex.spot/hex.sh`:

```sh
#!/bin/sh
case "$1" in
  search)
    query=$(sed -n 's/^input.openspot.query=//p')
    case "$query" in
      0x[0-9a-fA-F]*) printf 'item=%s\ntitle=%d\ndetail=%s in decimal\n' "$query" "$query" "$query" ;;
    esac
    ;;
  command)
    text=$(sed -n 's/^input.openspot.text=//p')
    case "$text" in
      '' | *[!0-9]*) openspot notify "Type a number after /hex, such as /hex 255." ;;
      *) openspot notify "$text is $(printf '0x%x' "$text")" ;;
    esac
    ;;
esac
```
![Hex's item, 255, with 0xff in decimal under it.](../images/hex-search.png)

Press `⌃Space` and type `0xff`. An item, 255, shows at the top of the search, with 0xff in decimal under it.

## How it works

`search = true` runs `hex.sh search`, a read, with the text as `input.openspot.query`. Your spot decides whether the
query is for it, and prints items, which join the search, or nothing. People choose in your spot's Settings whether
they show. [Run an action by name](../act/actions.md) says when such
a spot gets a sheet.

## How often it runs

| Your spot                     | Openspot asks                                                                      |
| ----------------------------- | ---------------------------------------------------------------------------------- |
| a JavaScript file             | At each key, inside the app.                                                       |
| a program with `stay = true`  | At each key, over the link to the running program.                                 |
| any other program             | Once typing pauses, about 100 ms by default, with only the latest query. It ends the earlier run first. |

So such a spot works best in [JavaScript](../further/javascript.md) or as one that [stays](../further/staying.md). At
each key, it can read a small file of [its cache](../remember/cache.md) instead of a slow source.

## A slash command

`command = ["hex"]` offers `/hex` in the search. Return runs `hex.sh command`, an act, with the word as
`input.openspot.name` and the rest of the line, maybe empty, as `input.openspot.text`. The name stays `hex` when a
person renames the command. A command word starts with a letter, and holds only letters, digits, `-` and `_`.

The run's first block decides what follows. `form=` asks with a [form](../act/forms.md#ask-from-an-item), `frame=` opens
your sheet on it, and `error=` is a failure. When the run prints nothing, the panel closes as the run ends.

While people type the command, the items of the spot's `search` show above its item, and Return on one presses it.

## Put your items in the search

`places = ["card", "search"]` adds the items of your `show` to the panel's search. Openspot indexes them, so it runs
nothing at each key. A match in an item's title shows above a match in its subtitle or keywords. Among matches of the
same kind, the items of a spot higher in the [search order](../use/the-panel.md#order-the-search) show first.

## Next

- [Ask for details in a form](../act/forms.md), which a slash command can open
- [Answer when the Mac changes](mac-events.md)
