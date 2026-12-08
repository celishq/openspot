# Answer as people type

Hex turns `0xff` into 255 as you type it in the panel's search. When you type `/hex 255` and press Return, a
notification says 255 is 0xff.

A spot answers what people type in one of three ways. `search` runs your spot with each query, for an answer only it can
work out. `command` offers a slash command, such as `/hex`, that runs when people press Return. `places` puts the items
your spot already shows into the search, so nothing runs at each key.

## Answer each query

Use `search` when the answer depends on the exact text, such as a number to convert. Hex's `hex.spot/spot.toml` turns on
`search`, and the command of [Offer a slash command](#offer-a-slash-command):

```toml
main = "hex.sh"
title = "Hex"
icon = "number"

[on]
search = true
command = ["hex"]
```

`search = true` runs `hex.sh search` with the text as `input.openspot.query`. Your spot decides whether the query is for
it. It prints items, which join the search, or nothing:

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

When you type `0xff`, an item, 255, shows at the top of the search, with 0xff in decimal under it.

A `search` run is a [read](../reference/protocol.md#the-words). People choose in your spot's Settings whether its items show.
[Run an action by name](../act/actions.md) says when such a spot gets a sheet.

## Keep each answer quick

A `search` run comes while people are still typing, so its answer races the next key. A spot that answers at each key
works best in [JavaScript](../further/javascript.md) or as one that [stays](../further/staying.md), since Openspot asks
any other program only once typing pauses; see
[How often search comes](../reference/protocol.md#how-often-search-comes). When its source is slow, read a small file of
[its cache](../remember/cache.md) instead.

## Offer a slash command

Search only shows an answer. To do something with the line people type, offer a command.

Use `command` for an act that takes a line of text, such as `/hex 255`. Hex's `command = ["hex"]` offers `/hex` in the
search. When people press Return, Openspot runs `hex.sh command` with the word and the rest of the line, which may be
empty:

```ini
input.openspot.name=hex
input.openspot.text=255
```

Hex answers with a notification, 255 is 0xff. [`[on]`](../reference/spot-toml.md#on) says which words a command may
take.

The run's [first block](../reference/protocol.md#the-answer) decides what follows. `form=` asks with a
[form](../act/forms.md#ask-from-an-item), `frame=` opens your sheet on it, and `error=` is a failure.

While people type the command, the items of your spot's `search` show above its item. Return on one of them presses it.

## Put your items in the search

Hex must run to know its answer. Many spots already show theirs on their card.

Use `places` when the items your spot shows are the answers, such as a list of bookmarks. Add `search` to the places of
your spot:

```toml
places = ["card", "search"]
```

Openspot indexes the items of your `show`, so it runs nothing at each key.
[Order the search](../use/the-panel.md#order-the-search) says which match shows first, and
[Places](../reference/spot-toml.md#places) lists each place.

## See also

- [Ask for details in a form](../act/forms.md) builds the form a slash command can open.
- [Answer when the Mac changes](mac-events.md) runs your spot on an event, not on a key.
