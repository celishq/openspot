# Attach what people work on

When people open the panel, what they work on, such as the page they read or the files they selected, shows beside the
search field as an attachment. Your spot can act on it, so people don't have to copy and paste between apps.

The examples on this page come from Page Title, a spot that copies the title of the page you read. Open the panel over
Safari, press Tab, and pick Copy title.

## Take a value

Use an action that takes an attachment when your spot works on what people have in front of them. Page Title takes the
front tab, which Active App attaches. Its `page-title.spot/spot.toml` declares an action with one required `url`
input:

```toml
main = "page-title.sh"
title = "Page Title"
icon = "textformat"

[uses]
clipboard = "Copies the title of the page."

[actions.copy-title]
title = "Copy title"
offers = ["attachments"]
inputs.url = { type = "url", required = true }
```

`page-title.sh` reads the attachment's title and copies it:

```sh
#!/bin/sh
. "$OPENSPOT_SH"
case "$1" in
  copy-title)
    printf '%s' "$(value openspot.title)" | openspot clipboard copy
    openspot notify "Copied the title."
    ;;
esac
```

## How it takes it

Page Title never names Active App, the source that attaches the tab. Openspot matches the two by the kind of value: an
action shows under the attachment when it has a `title` and one required input of the attachment's kind:

- `url` for a link
- `text` for words
- `[file]` for files
- [`attachment`](#take-any-kind) for any kind
- [`pipe`](#take-the-bytes) for the bytes of any kind

Its other inputs are optional. [`takes`](../reference/spot-toml.md#actionsid) narrows it, such as `takes = ["image"]`.
Its item shows the action's title over your spot's title.

When people pick it, Openspot closes the panel, so a paste or a key goes to the app in front. Then it runs the action
with the value and the attachment's title, such as `input.url=` and `input.openspot.title=`.

The action also shows in the `⌘K` menu of the attachment. In the menu of an item whose value it takes, it shows after
the item's own actions. Tab on a search item hands its value too.

## Take files

People hand files from more places than the field, such as a drop on your card. Files reach a spot only through an
action whose input has the type `[file]`. The action gets one `input.<name>=` line for each file. An attachment, Tab and
a drop on your card all run it. When several actions take a drop, the `⌘K` menu opens with only those and the files as
an attachment, and Return runs the first.

## Take the bytes

Give an action a `pipe` input when your program works on bytes, such as a picture, and not on a path. Optimize, from
[Pipe through another spot](other-spots.md#pipe-through-another-spot), takes pictures:

```toml
[actions.optimize]
title = "Optimize"
offers = ["attachments"]
takes = ["image"]
inputs.picture = { type = "pipe", required = true }
outputs.picture = { type = "pipe" }
```

Copy a picture, open the panel, press Tab, and pick Optimize. Your program reads the bytes with `openspot pipe in`:

- A copied picture comes as its bytes, and Openspot writes no file for it.
- A file, from an attachment or a drop on your card, comes as the bytes of the file. It takes one file, not a folder.
- A link or a text comes as its UTF-8.

What your program sends with `openspot pipe out` replaces the clipboard when the action ends well: a picture as a
picture, other bytes as text.

## Offer an action

Copy title means nothing without a page, so Page Title offers it only on an attachment, with
`offers = ["attachments"]`. Such an action doesn't show in the search, the `⌘K` menu or the keys. To show it only for some values, give its input a
[`pattern`](../reference/spot-toml.md#an-input). [`offers`](../reference/spot-toml.md#offers) gives the order of the
actions.

People can take your spot's actions out of these menus with its
[Context Menu switch](../use/the-panel.md#choose-where-a-spot-shows), or with
`openspot setting set --spot <id> menu false`.

## Take any kind

Copy title needs a link. An action that keeps whatever people hand it, such as a note to self, works on a link, words
or files alike. Give it an input of type `attachment`. An input named `page` comes as `input.page.url=`,
`input.page.text=`, or `input.page.file=` once for each file. A timer of the action takes the same:

```sh
openspot timer add <time> keep page.url=https://example.com
```

## Open your sheet on the value

Copy title runs at once, since it has nothing to ask. Use `close = false` on the action when people should choose before
it runs. Return then opens your sheet on the value instead of running the action.

- Until the sheet closes, each of its calls gets the value as the action would, and the attachment's app as
  `input.openspot.app=`.
- The sheet shows Loading… until `show` answers.
- A [form](../act/forms.md) that `show` prints replaces the list. Return calls its action with its values and the
  attachment's value, and Save shows its `wait` until the action answers. Esc closes the sheet.
- With a [`pipe` input](#take-the-bytes), each call of the sheet gets only the value's title. The first call of the
  action that the form makes gets the bytes, and its `pipe` output replaces the clipboard when it ends well.
- With every value at hand, your spot calls the action itself.

## See also

- [Talk to other spots](other-spots.md) calls an action of another spot by name.
- [`[actions.<id>]`](../reference/spot-toml.md#actionsid) lists every key of an action, such as `offers` and `takes`.
- [Hand what you work on to a spot](../use/hand-to-a-spot.md) shows attachments from the side of people.
- [Put what people work on in the field](a-source.md) makes a source that gives a value.
