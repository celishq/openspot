# Answer as people type

Your spot can answer what people type in the panel's search in three ways: with an answer it works out from the text,
with a slash command, or with the items it already shows.

Hex turns `0xff` into 255 as you type it, and answers `/hex 255` with a notification that says 255 is 0xff.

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
. "$OPENSPOT_SH"
case "$1" in
  search)
    query=$(value openspot.query)
    case "$query" in
      0x[0-9a-fA-F]*) printf 'item=%s\ntitle=%d\ndetail=%s in decimal\n' "$query" "$query" "$query" ;;
    esac
    ;;
  command)
    text=$(value openspot.text)
    case "$text" in
      '' | *[!0-9]*) openspot notify "Type a number after /hex, such as /hex 255." ;;
      *) openspot notify "$text is $(printf '0x%x' "$text")" ;;
    esac
    ;;
esac
```

![Hex's item, 255, with 0xff in decimal under it.](../images/hex-search.png)

## Answer each query

Use `search` when the answer depends on the exact text. `search = true` runs `hex.sh search` with the text as
`input.openspot.query`. Your spot prints items, which join the search, or nothing when the query isn't for it.

The answer races the next key. Openspot asks a spot in [JavaScript](../further/javascript.md), or one that
[stays](../further/staying.md), at each key, and any other program only
[once typing pauses](../reference/protocol.md#how-often-search-comes). When the source is slow, answer from
[a cache](../remember/cache.md).

## Offer a slash command

Use a command to act on the line people type. `command = ["hex"]` offers `/hex`, and Return runs `hex.sh command` with the
rest of the line, which may be empty:

```ini
input.openspot.name=hex
input.openspot.text=255
```

The run can also print a [form](../act/forms.md), a frame, which opens your sheet on it, or an error; see
[The answer](../reference/protocol.md#the-answer). While people type the command, the items of your `search` show above it.

## Put your items in the search

When your answers are the items your spot already shows, such as a list of bookmarks, add `search` to its
[places](../reference/spot-toml.md#places). Openspot indexes the items of your `show`, so it runs nothing at each key:

```toml
places = ["card", "search"]
```

## Take text after an item's name

To let people type `docs open panel` and run your item Docs with "open panel", give the item a `placeholder`; see
[An item that takes text](../reference/blocks.md#an-item-that-takes-text).

## See also

- [`[on]`](../reference/spot-toml.md#on) says which words a command may take.
- [Find things in the search](../use/search.md) shows how people order the search and hide items from it.
