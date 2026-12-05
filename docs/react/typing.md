# Answer as people type

You'll build Hex. Type `0xff` in the panel's search, and a row shows 255 as you type. Type `/hex 255`, press Return,
and a notification says 255 is 0xff.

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

Press `⌃Space` and type `0xff`. A row, 255, shows at the top of the search, with 0xff in decimal under it.

## How it works

`search = true` says that your spot answers what people type. Openspot runs `hex.sh search`, a read, with the text:

```ini
input.openspot.query=0xff
```

Your spot decides whether the query is for it. Hex prints a row for a query that starts with `0x`, and exits with
nothing for any other. The rows it prints join the search's own. Whether they show is the person's switch, in your
spot's Settings. Hex has no sheet of its own; [Run an action by name](../act/actions.md) says when such a spot gets one.

## How often it runs

| Your spot                     | Openspot asks                                                                      |
| ----------------------------- | ---------------------------------------------------------------------------------- |
| a JavaScript file             | At each key, inside the app.                                                       |
| a program with `stay = true`  | At each key, over the link to the running program.                                 |
| any other program             | Once typing pauses, about 100 ms by default, with only the latest query. It ends the run before. |

So a spot that answers as people type is best [JavaScript](../further/javascript.md) or one that
[stays](../further/staying.md). It can keep what it searches in a small file of [its cache](../remember/cache.md), and
read that at each key instead of a slow source.

## A slash command

`command = ["hex"]` gives your spot the slash command `/hex`, which the search offers as a row. Return runs
`hex.sh command`, an act, with the word and the rest of the line:

```ini
input.openspot.name=hex
input.openspot.text=255
```

`openspot.text` can be empty. People can rename the word in their config, and `openspot.name` stays `hex`. A command
word starts with a letter, and holds only letters, digits, `-` and `_`.

The run's first block decides what follows. `form=` asks with a [form](../act/forms.md#ask-from-a-row), `frame=` opens
your sheet on it, and `error=` is a failure. When the run prints nothing, the panel closes as it ends.

While people type a command of a spot that also answers the search, the rows of its `search` show above the command's
row. Return on such a row presses it, so a row can show what the command will do, and do it.

## Put your rows in the search

`places = ["card", "search"]` adds the rows of your `show` to the panel's search. Openspot indexes them and runs nothing
at each key. With it, Ports from [your first spot](../first-spot.md) finds `:3000` when you type `node`.

A match in a row's title shows above a match in its subtitle or keywords. Among matches of the same kind, the rows of a
spot higher in the person's [search order](../../MANUAL.md#order-the-search) show first.

## Next

- [Ask for details in a form](../act/forms.md), which a slash command can open
- [Answer when the Mac changes](mac-events.md)
