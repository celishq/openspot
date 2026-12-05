# Answer as people type

You'll build Hex. Type `0xff` in the panel's search, and a row shows 255 as you type. Type `/hex 255`, press Return,
and a notification says 255 is 0xff.

## Make the spot

`hex.spot/spot.toml`:

```text
main = "hex.sh"
title = "Hex"
icon = "number"

[on]
search = true
command = ["hex"]
```

`hex.spot/hex.sh`:

```text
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

`search = true` says that your spot answers what people type. Openspot runs `hex.sh search` and sends what people typed on stdin:

```ini
input.openspot.query=0xff
```

Your spot decides whether the query is for it. Hex prints a row for a query that starts with `0x`, and exits with
nothing for any other. The rows your script prints join the search's own. A search run is a read; see
[Words Openspot calls](../reference/spot-toml.md#words-openspot-calls).

Whether your spot's answers show is the person's switch, in your spot's Settings.

Hex has no sheet of its own. A spot with `search`, or with an action that has a title, gets a sheet only when `[on]`
also names an event or `every`.

## How often it runs

How often Openspot asks depends on what your spot is:

| Your spot                     | Openspot asks                                                                      |
| ----------------------------- | ---------------------------------------------------------------------------------- |
| a JavaScript file             | At each key, inside the app.                                                       |
| a program with `stay = true`  | At each key, over the link to the running program.                                 |
| any other program             | Once typing pauses, about 100 ms by default, with only the latest query. It ends the run before. |

```text
keys:     0   x   f   f
JS, stay: ▲   ▲   ▲   ▲      each key asks
program:              ·─100 ms─▲   one run, with 0xff
```

So a spot that answers as people type should be [JavaScript](../further/javascript.md) or
[stay](../further/staying.md). It can keep what it searches in a small file of [its cache](../remember/cache.md), and
read that at each key instead of a slow source.

`command` gives your spot a slash command. People type `/hex`, and the search offers it as a row. Return runs
`hex.sh command` with the word and the rest of the line:

```ini
input.openspot.name=hex
input.openspot.text=255
```

A command run is an act, so it may change the Mac. `openspot.text` can be empty, so check it. People can rename the word in
their config, and `openspot.name` is still `hex`.

If the run's first block is `form=`, Openspot asks with a [form](../act/forms.md#ask-from-a-row). If it is `frame=`,
your sheet opens and shows it. If it is `error=`, the run failed. If it prints nothing, the panel closes when the run ends.

A command word starts with a letter, and holds only letters, digits, `-` and `_`.

While people type a command of a spot that also answers the search, such as `/hex`, the rows of your `search` show
above the command's row. Return on such a row presses it, so a row can show what the command will do, and do it.

## Put your rows in the search

`places = ["card", "search"]` at the top of `spot.toml` adds the rows of your `show` to the panel's search. Openspot
indexes them and runs nothing at each key. With it, Ports from [your first spot](../first-spot.md) finds `:3000` when
you type `node`, with no `search` handler.

A match in a row's title shows above a match in its subtitle or keywords. Among matches of the same kind, the rows
of a spot higher in the person's [search order](../../MANUAL.md#order-the-search) show first.

## The keys

| Key       | Table   | Is                                                                       |
| --------- | ------- | ------------------------------------------------------------------------ |
| `search`  | `[on]`  | `true`: your spot answers what people type.                              |
| `places`  | the top | `["card", "search"]` to add your rows to the search.                     |
| `command` | `[on]`  | The words of your slash commands, such as `["hex"]`.                     |

## Next

- [Ask for details in a form](../act/forms.md), which a slash command can open
- [Answer when the Mac changes](mac-events.md)
