# Answer as people type

People type in the panel's search, and your spot can answer in three ways: with an answer it works out from the text,
with a slash command, or with the items it already shows.

The examples on this page come from Hex, a spot that turns `0xff` into 255 as you type it, and answers `/hex 255` with a
notification that says 255 is 0xff. Each section shows only the lines it adds, and [the whole spot](#the-whole-spot) is
at the end.

## Answer each query

Use `search` when the answer depends on the exact text, such as a number to convert. Hex turns it on in the `[on]` table
of its `spot.toml`:

```toml
[on]
search = true
```

`search = true` runs `hex.sh search` with the text as `input.openspot.query`. Your spot decides whether the query is for
it. It prints items, which join the search, or nothing. Hex reads the query with `value`, from the
[shell helper](../reference/protocol.md#the-shell-helper), and answers only a hex number:

```sh part
search)
  query=$(value openspot.query)
  case "$query" in
    0x[0-9a-fA-F]*) printf 'item=%s\ntitle=%d\ndetail=%s in decimal\n' "$query" "$query" "$query" ;;
  esac
  ;;
```

![Hex's item, 255, with 0xff in decimal under it.](../images/hex-search.png)

When you type `0xff`, an item, 255, shows at the top of the search, with 0xff in decimal under it.

A `search` run is a [read](../reference/protocol.md#the-words). People choose in your spot's Settings whether its
items show.
[Run an action by name](../act/actions.md) says when such a spot gets a sheet.

## Keep each answer quick

A `search` run comes while people are still typing, so its answer races the next key. A spot that answers at each key
works best in [JavaScript](../further/javascript.md) or as one that [stays](../further/staying.md), since Openspot asks
any other program only once typing pauses; see
[How often search comes](../reference/protocol.md#how-often-search-comes). When its source is slow, read a small file of
[its cache](../remember/cache.md) instead.

## Offer a slash command

A search answer only shows. To act on the line people type, such as to send a notification, offer a command. Hex adds
its word to `[on]`:

```toml
command = ["hex"]
```

This offers `/hex` in the search. When people press Return, Openspot runs `hex.sh command` with the word and the rest of
the line, which may be empty:

```ini
input.openspot.name=hex
input.openspot.text=255
```

Hex reads the rest of the line and answers a number with a notification:

```sh part
command)
  text=$(value openspot.text)
  case "$text" in
    '' | *[!0-9]*) openspot notify "Type a number after /hex, such as /hex 255." ;;
    *) openspot notify "$text is $(printf '0x%x' "$text")" ;;
  esac
  ;;
```

For `/hex 255`, the notification says 255 is 0xff. [`[on]`](../reference/spot-toml.md#on) says which words a command may
take.

The run's [first block](../reference/protocol.md#the-answer) decides what follows. `form=` asks with a
[form](../act/forms.md#ask-from-an-item), `frame=` opens your sheet on it, and `error=` is a failure.

While people type the command, the items of your spot's `search` show above its item. Return on one of them presses it.

## Put your items in the search

Hex has to run to know its answer. A list of bookmarks doesn't: its answers are the items it already shows. For such a
spot, add `search` to its places:

```toml
places = ["card", "search"]
```

Openspot indexes the items of your `show`, so it runs nothing at each key.
[Order the search](../use/the-panel.md#order-the-search) says which match shows first, and
[Places](../reference/spot-toml.md#places) lists each place.

## The whole spot

<details>
<summary>Hex</summary>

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

</details>

## See also

- [Ask for details in a form](../act/forms.md) builds the form a slash command can open.
- [Answer when the Mac changes](mac-events.md) runs your spot on an event, not on a key.
