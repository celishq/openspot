# Attach what people work on

When people open the panel, what they work on, such as the page they read or the files they selected, shows beside the
search field as an attachment. Your spot can act on it, so people don't copy and paste between apps.

Page Title copies the title of the page you read. Open the panel over Safari, press Tab, and pick Copy title.

`page-title.spot/spot.toml`:

```toml
main = "page-title.sh"
title = "Page Title"
icon = "textformat"

[actions.copy-title]
title = "Copy title"
offers = ["attachments"]
inputs.url = { type = "url", required = true }
```

`page-title.spot/page-title.sh`:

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

Openspot matches an attachment and an action by the kind of value. A taking action, one with a
`title` and one required input of that kind, shows under the attachment. Its other inputs are optional. The type of the
required input is one of:

- `url` for a link
- `text` for words
- `[file]` for files, as one `input.<name>=` line for each
- [`attachment`](#take-any-kind) for any kind
- [`pipe`](#take-the-bytes) for the bytes of any kind

[`takes`](../reference/spot-toml.md#takes) narrows it, such as `takes = ["image"]`, and a
[`pattern`](../reference/spot-toml.md#an-input) on the input shows it only for some links or words.

When people pick the action, Openspot closes the panel, then runs it with the value and the attachment's title, such as
`input.url=` and `input.openspot.title=`. The tab of a browser also gives `input.openspot.site=` and
`input.openspot.description=`, when its page names them. A drop on your card runs it too, and so does the `⌘K` menu of any item whose value
it takes.

## Offer an action

With `offers = ["attachments"]`, Copy title shows only for an attachment, not in the search, your spot's `⌘K` menu or its
keys. [`offers`](../reference/spot-toml.md#offers) has its other values.

## Take any kind

For an action that keeps whatever people hand it, such as a note to self, give it an input of type `attachment`. An input
named `page` comes as `input.page.url=`, `input.page.text=` or `input.page.file=`; see
[Types](../reference/spot-toml.md#types).

## Take the bytes

Give an action a `pipe` input when your program works on bytes, such as a picture, and not on a path. It reads them with
`openspot pipe in`, and what it sends with `openspot pipe out` replaces the clipboard.
[Pipe through another spot](other-spots.md#pipe-through-another-spot) shows one.

## Open your sheet on the value

When people should choose something before the action runs, set `close = false` on it. Return then opens your sheet on the
value in place of running the action, and your `show` gets the value;
[A sheet on an attachment](../reference/spot-toml.md#a-sheet-on-an-attachment) has the rules.

## See also

- [Put what people work on in the field](a-source.md) makes a source that gives a value.
- [Hand what you work on to a spot](../use/hand-to-a-spot.md) shows attachments from the side of people.
