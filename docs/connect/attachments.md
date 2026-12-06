# Attach what people work on

People open the panel over the app they work in. A source spot puts what they work on, such as the front tab, in the
field as an attachment. Tab lists each spot and action that takes it, and Return hands it to one.

You'll build Page Title, which copies the title of the front tab that Browser Tab attaches.

## Take a value

`page-title.spot/spot.toml`:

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

Over Safari, press Tab and pick Copy title.

## How it takes it

An action shows under the attachment when it has a `title` and one required input of the attachment's kind: `url` for a link,
`text` for words, `[file]` for files, or [`attachment`](#take-any-kind) for any. Its other inputs are optional.
[`takes`](../reference/spot-toml.md#actionsid) narrows it, such as `takes = ["image"]`. Its item shows the action's title
over your spot's title.

When people pick it, Openspot closes the panel, so a paste or a key goes to the app in front. Then it runs the action
with the value and the attachment's title, such as `input.url=` and `input.openspot.title=`.

The action also shows in the `⌘K` menu of the attachment, and of an item whose value it takes, after the item's own acts. Tab on
a search item hands its value too.

Files reach a spot only through an action whose input has the type `[file]`. It gets one `input.<name>=` line for each
file. An attachment, Tab and a drop on your card all run it. When several actions take a drop, the `⌘K` menu opens with only
those and the files as an attachment, and Return runs the first.

## Offer an action

`offers = ["attachments"]` shows an action only for an attachment, not in the search, the `⌘K` menu or the keys. A [`pattern`](../reference/spot-toml.md#an-input) on its input shows it only for the values that match.

The items come in this order, five at most: Openspot's own actions for the value's type, in the order people keep
([Hand what you work on to a spot](../use/hand-to-a-spot.md)); then the actions whose `pattern` matches; then the rest.
People can take your spot's actions out of these menus with its Context Menu switch, or with
`openspot setting set --spot <id> menu false`.

## Take any kind

An input of type `attachment` takes a link, words or files. An input named `page` comes as `input.page.url=`,
`input.page.text=`, or `input.page.file=` once for each file. A timer of the action takes the same, such as
`openspot timer add <time> keep page.url=https://example.com`.

## Open your sheet on the value

With `close = false` on the action, Return opens your sheet on the value instead, so people can choose first.

- Until the sheet closes, each of its calls gets the value as the action would, and the attachment's app as
  `input.openspot.app=`.
- The sheet shows Loading… until `show` answers.
- A [form](../act/forms.md) that `show` prints replaces the list. Return calls its action with its values and the
  attachment's value, and Save shows its `wait` until the action answers. Esc closes the sheet.
- With every value at hand, your spot calls the action itself.

## Give a value

A source has `attachment` in its `[uses]` and adds an attachment with `openspot attachment add`. It runs in one of two ways:

- `"openspot.attachment.pick"` in `[on]` takes a regular expression of the front app's bundle ID. `"browsers"` takes
  each browser Openspot reads, and each that people add in [config.toml](../use/hand-to-a-spot.md). The attachment shows at
  once over a matching app, and the source runs when Tab first picks it while the panel is open. Use it for a slow read.
  It's the only way to tie a source to an app.
- `"openspot.panel.open" = true` runs `show` each time the panel opens, and the attachment shows once it adds a value. Use it
  for a quick read, such as the clipboard.

`clock-tab.spot/spot.toml`:

```toml
main = "clock-tab.sh"
title = "Clock Tab"

[uses]
attachment = "Puts the time in the panel's field over Clock."

[on]
"openspot.attachment.pick" = "^com\\.apple\\.clock$"
```

`clock-tab.spot/clock-tab.sh`:

```sh
#!/bin/sh
case "$1" in
  openspot.attachment.pick) openspot attachment add text="$(date +%H:%M)" title="The time" app=com.apple.clock ;;
esac
```

What `openspot attachment add` takes:

- `file=`, `url=` or `text=`: the value. Give `file=` once for each file; several make one attachment.
- `title=`: the words under the field. `app=`: the app whose icon the attachment shows. `icon=`: as `icon` in `spot.toml`.
- With no arguments, it reads the same lines on stdin, as `openspot browser tab` prints them. No value there adds nothing.
- Blocks on stdin after the value are what the attachment holds, drawn under the field in two lines with the
  [`attachments:`](../reference/classes.md#prefixes) prefix. Only `text`, `number` and `picture` blocks may follow a first
  block of frame keys, such as `class`. Another kind fails with exit code 2.
- `--id <id>` names the attachment, so a later add with that id replaces it. Without it, the id comes from the value, so the
  same value stays one attachment.
- `--for <time>`, such as `90` or `2m`, keeps the attachment that long, across opens, even while the panel shows. Without it,
  the attachment lasts until the panel closes. Files gives each new file the rest of its 2 minutes.

The attachment shows the value's `icon=`. Without one, it shows the spot's `icon` when that's an image file, then the icon of
the app in front when the value comes from it, then the spot's symbol. An attachment shows only when some spot has an item for
it, and a source runs only when some spot has an item for some kind.

### Read what people work on

`openspot browser tab`, `browser tabs` and `selection read` need `context` in `[uses]`. They take the app's bundle ID,
which `openspot.attachment.pick` gets as `input.openspot.value`. Only `openspot front app` says which app is in front,
so an `openspot.panel.open` source runs it first, then the reader of that app.

### What the field says

For `openspot.attachment.pick`, and for `show` of an `openspot.panel.open` source:

- While it runs: `Reading <app>…`. When it adds nothing: `Nothing to attach from <app>`.
- When it fails, or gives no answer in 3 seconds by default, the field says why. While the field is empty, the first item
  is the fix: the `link=` of its `error=` or of a failed `openspot` command, such as Allow Automation, or else Open
  Settings at the source's page. The next Tab reads again.

### Where a source shows

A source stays off the panel and out of search, unless `"openspot.sheet.open"` or `"openspot.sheet.text"` gives it a
sheet, as Files does. People hide its attachment in its Settings, or with
`openspot setting set --spot <id> attachment false`; `true` shows it again. A hidden source runs nothing when the panel
opens, and its spot stays on.

## Hand on an item

An item with `url=`, `text=` or `file=` stands for that value. Tab on it closes the sheet, shows the value as your spot's
attachment, and lists what takes it. Return hands it on with the item's title. Tab does nothing when no spot on the panel
takes it.

## Next

- [Use another spot](other-spots.md)
- [spot.toml](../reference/spot-toml.md)
