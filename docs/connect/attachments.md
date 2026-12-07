# Attach what people work on

People open the panel over the app they work in. A source spot puts what they work on, such as the front tab, in the
field as an attachment. Then Tab lists each spot and action that takes it, and Return hands it to one. So your spot meets
an attachment in one of two ways: an action of yours takes it, or your spot is a source that gives it.

## Take a value

Use an action that takes an attachment when your spot works on what people have in front of them. Page Title copies the
title of the front tab, which Browser Tab attaches. Its `page-title.spot/spot.toml` declares an action with one required
`url` input:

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

To try it, open the panel over Safari, press Tab, and pick Copy title.

## How it takes it

An action shows under the attachment when it has a `title` and one required input of the attachment's kind:

- `url` for a link
- `text` for words
- `[file]` for files
- [`attachment`](#take-any-kind) for any kind

Its other inputs are optional. [`takes`](../reference/spot-toml.md#actionsid) narrows it, such as `takes = ["image"]`.
Its item shows the action's title over your spot's title.

When people pick it, Openspot closes the panel, so a paste or a key goes to the app in front. Then it runs the action
with the value and the attachment's title, such as `input.url=` and `input.openspot.title=`.

The action also shows in the `⌘K` menu of the attachment. In the menu of an item whose value it takes, it shows after
the item's own actions. Tab on a search item hands its value too.

## Take files

Files reach a spot only through an action whose input has the type `[file]`. The action gets one `input.<name>=` line
for each file. An attachment, Tab and a drop on your card all run it. When several actions take a drop, the `⌘K` menu
opens with only those and the files as an attachment, and Return runs the first.

## Offer an action

Use `offers = ["attachments"]` for an action that makes sense only on an attachment. The action then shows only for an
attachment, not in the search, the `⌘K` menu or the keys. To show it only for some values, give its input a
[`pattern`](../reference/spot-toml.md#an-input).

The items come in this order, five at most:

1. Openspot's own actions for the value's type, in the order people keep; see
   [Hand what you work on to a spot](../use/hand-to-a-spot.md).
2. The actions whose `pattern` matches.
3. The rest.

People can take your spot's actions out of these menus with its
[Context Menu switch](../use/the-panel.md#choose-where-a-spot-shows), or with
`openspot setting set --spot <id> menu false`.

## Take any kind

Use an input of type `attachment` when your action works on a link, words or files alike. An input named `page` comes as
`input.page.url=`, `input.page.text=`, or `input.page.file=` once for each file. A timer of the action takes the same:

```text
openspot timer add <time> keep page.url=https://example.com
```

## Open your sheet on the value

Use `close = false` on the action when people should choose before it runs. Return then opens your sheet on the value
instead of running the action.

- Until the sheet closes, each of its calls gets the value as the action would, and the attachment's app as
  `input.openspot.app=`.
- The sheet shows Loading… until `show` answers.
- A [form](../act/forms.md) that `show` prints replaces the list. Return calls its action with its values and the
  attachment's value, and Save shows its `wait` until the action answers. Esc closes the sheet.
- With every value at hand, your spot calls the action itself.

## Give a value

A source puts a value in the field. It has `attachment` in its `[uses]`, and adds the value with
`openspot attachment add`. It runs in one of two ways:

- `"openspot.attachment.pick"` in `[on]` takes a regular expression of the front app's bundle ID. `"browsers"` takes
  each browser Openspot reads, and each that people add in [config.toml](../use/hand-to-a-spot.md). The attachment shows
  at once over a matching app, and the source runs when Tab first picks it while the panel is open. Use it for a slow
  read. It's the only way to tie a source to an app.
- `"openspot.panel.open" = true` runs `show` each time the panel opens, and the attachment shows once it adds a value.
  Use it for a quick read, such as the clipboard.

Clock Tab puts the time in the field over Clock. Its `clock-tab.spot/spot.toml` ties it to Clock's bundle ID:

```toml
main = "clock-tab.sh"
title = "Clock Tab"

[uses]
attachment = "Puts the time in the panel's field over Clock."

[on]
"openspot.attachment.pick" = "^com\\.apple\\.clock$"
```

`clock-tab.sh` adds the time with a title and Clock's icon:

```sh
#!/bin/sh
case "$1" in
  openspot.attachment.pick) openspot attachment add text="$(date +%H:%M)" title="The time" app=com.apple.clock ;;
esac
```

### What `openspot attachment add` takes

- `file=`, `url=` or `text=` is the value. Give `file=` once for each file; several make one attachment.
- `title=` is the words under the field. `app=` is the app whose icon the attachment shows. `icon=` is as `icon` in
  `spot.toml`.
- With no arguments, it reads the same lines on stdin, as `openspot browser tab` prints them. No value there adds
  nothing.
- Blocks on stdin after the value are what the attachment holds, drawn under the field in two lines with the
  [`attachments:`](../reference/classes.md#prefixes) prefix. Only `text`, `number` and `picture` blocks may follow a
  first block of frame keys, such as `class`. Another kind fails with exit code 2.
- `--id <id>` names the attachment, so a later add with that id replaces it. Without it, the id comes from the value, so
  the same value stays one attachment.
- `--for <time>`, such as `90` or `2m`, keeps the attachment that long, across opens, even while the panel shows. Without
  it, the attachment lasts until the panel closes. Files gives each new file the rest of its 2 minutes.

The attachment shows the value's `icon=`. Without one, it shows the spot's `icon` when that's an image file, then the
icon of the app in front when the value comes from it, then the spot's symbol. An attachment shows only when some spot
has an item for it, and a source runs only when some spot has an item for some kind.

### Read what people work on

[What people work on](../reference/commands.md#what-people-work-on) lists the commands that read it, such as
`openspot browser tab`. They take the app's bundle ID, which `openspot.attachment.pick` gets as `input.openspot.value`.
Only `openspot front app` says which app is in front, so an `openspot.panel.open` source runs it first, then the reader
of that app.

### What the field says

For `openspot.attachment.pick`, and for `show` of an `openspot.panel.open` source:

- While it runs, the field says `Reading <app>…`. When it adds nothing, it says `Nothing to attach from <app>`.
- When it fails, or gives no answer in 3 seconds by default, the field says why. While the field is empty, the first
  item is the fix: the `link=` of its `error=` or of a failed `openspot` command, such as Allow Automation, or else Open
  Settings at the source's page. The next Tab reads again.

### Where a source shows

A source stays off the panel and out of search, unless `"openspot.sheet.open"` or `"openspot.sheet.text"` gives it a
sheet, as Files does. People hide its attachment in its Settings, or with
`openspot setting set --spot <id> attachment false`; `true` shows it again. A hidden source runs nothing when the panel
opens, and its spot stays on.

## Hand on an item

Use an item with `url=`, `text=` or `file=` when it stands for that value, so people can hand it to another spot. Tab on
it closes the sheet, shows the value as your spot's attachment, and lists what takes it. Return hands it on with the
item's title. Tab does nothing when no spot on the panel takes it.

## See also

- [Talk to other spots](other-spots.md) calls an action of another spot by name.
- [`[actions.<id>]`](../reference/spot-toml.md#actionsid) lists every key of an action, such as `offers` and `takes`.
- [Hand what you work on to a spot](../use/hand-to-a-spot.md) shows attachments from the side of people.
