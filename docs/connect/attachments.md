# Attach what people work on

People open the panel over the app they work in. A source spot puts what they work on, such as the front tab, in the
panel's field as a chip. Tab lists each spot and action that takes it, and Return hands it to one.

You'll build Page Title, which takes the front tab from Browser Tab, a source that comes with Openspot, and copies its
title.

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

Open the panel over Safari, press Tab, and pick Copy title. It copies the title of the tab.

## How it takes it

An action shows as a row under the chip when it has a `title` and one required input of the chip's kind: `url` for a
link, `text` for words, `[file]` for files, or [`attachment`](#take-any-kind) for any. Its other inputs are optional.
[`takes`](../reference/spot-toml.md#actionsid) narrows it, such as `takes = ["image"]`.

The row shows the action's title over your spot's title. A pick runs the action with the value, and the chip's title as
`input.openspot.title`, such as `input.url=https://example.com/a` and `input.openspot.title=Example`. Openspot closes
the panel first, so a paste or a key that the action sends goes to the app in front.

The action also shows in the `⌘K` menu of the chip, and of a row whose value it takes, after the row's own acts. Tab on
a row of the panel's search hands its value too.

Files reach a spot one way: an action whose input has the type `[file]`, which gets one `input.<name>=` line for each
file. A chip, a Tab and a drop on your card all run it. A drop on your card picks by the files:

```text
drop of photo.png on the card
  ├─ one action takes it ───▶ it runs at once
  └─ several take it ───────▶ the ⌘K menu opens with only those actions,
                              and photo.png attached as a chip; Return runs the first
```

## Offer an action

An action that takes a value is also a command that people run from the search, the `⌘K` menu or a key. With
`offers = ["attachments"]`, it shows only for a chip. A [`pattern`](../reference/spot-toml.md#an-input) on its input,
such as `"^https://github\\.com/.+/pull/\\d+"`, shows it only for the values that match.

The rows come in this order, five at most: Openspot's own actions for the value's type, such as Open and Copy URL for
a link, in the order the person keeps ([Hand what you work on to a spot](../../MANUAL.md#hand-what-you-work-on-to-a-spot));
then the actions whose `pattern` matches; then the other actions.

People take each such action of your spot out of these menus with its Context Menu switch in Settings, or with
`openspot setting set --spot <id> menu false`.

## Take any kind

An input of type `attachment` takes a link, words or files, so one action shows for every chip. An input named `page`
comes as `input.page.url=`, `input.page.text=`, or `input.page.file=` once for each file. A timer of such an action
takes the same lines, such as `openspot timer add <time> keep page.url=https://example.com`.

## Open your sheet on the value

With `close = false` on the action, Return opens your sheet on the chip's value in place of running the action. Use it
when people choose something first, such as when to snooze.

- Until the sheet closes, each call of it, such as `show`, its typed text or a press, gets the value as the action
  would, and the bundle ID of the chip's app as `input.openspot.app=`.
- The sheet shows Loading… until `show` answers.
- A [form](../act/forms.md) that `show` prints opens in place of the list. Return calls the form's action with its
  values and the chip's value, and Save shows the form's `wait` until it answers. Esc closes the sheet.
- When your spot already has every value, it calls the action itself, with no form.

## Give a value

A source has `attachment` in its `[uses]`, and puts a value in the field with `openspot attachment add`. It runs in one
of two ways:

- `"openspot.attachment.pick"` in `[on]` takes a regular expression of the front app's bundle ID, or `"browsers"` for
  each browser that Openspot reads and each that people add in [config.toml](../../MANUAL.md#hand-what-you-work-on-to-a-spot).
  The chip shows at once over a matching app, and the source runs when Tab first picks it in that open of the panel.
  Use it for a slow read, or one that asks the app. Only this way ties a source to an app.
- `"openspot.panel.open" = true` runs `show` at each open of the panel, and the chip shows once it adds a value. Use it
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

`openspot attachment add` takes the value, `file=` once for each file, `url=` or `text=`. `title=` is the words under
the field, `app=` the bundle ID of the app whose icon the chip shows, and `icon=` what `icon` of `spot.toml` takes.
With no words, it reads the same lines on stdin, as `openspot browser tab` prints them, and adds nothing when they hold
no value.

Blocks on stdin after the value draw what the chip holds under the field, in place of its title, in the room of two
lines. They may be `text`, `number` and `picture` blocks, after a first block of the frame's own keys, such as `class`.
The [`attachments:`](../reference/classes.md#prefixes) prefix applies there. Any other kind fails with exit code 2:

```text
printf 'url=%s\ntitle=%s\n\ntext=host\nvalue=%s\n' "$url" "$title" "$host" | openspot attachment add
```

### Chips

- Each call adds one chip. Several `file=` in one call make one chip.
- A chip's id comes from its value, so the same value added again in one open stays one chip. `--id <id>`, before the
  value, names the chip, and a later call with the same id replaces it.
- A chip lasts until the panel closes. `--for <time>`, such as `90` or `2m`, keeps it that long, across opens, and it
  leaves when its time ends, even while the panel shows. Files gives each new file the rest of its 2 minutes.
- The chip shows the value's `icon=`, else the spot's `icon` when that is an image file, else the icon of the app in
  front when the value is of that app, else the spot's symbol.
- A chip shows only when some spot has a row for it, and a source runs only when some spot has a row for some kind.

### Read what people work on

`openspot browser tab`, `openspot browser tabs` and `openspot selection read` read inside Openspot, and need `context`
in `[uses]`. Each takes the app's bundle ID, which `openspot.attachment.pick` gets as `input.openspot.value`:

```text
openspot.attachment.pick) tab=$(openspot browser tab "$(value openspot.value)") && printf '%s\n' "$tab" | openspot attachment add ;;
```

Only `openspot front app` reads which app is in front, so an `openspot.panel.open` source reads it first:

```text
show)
  app=$(openspot front app | sed -n 's/^app=//p')
  [ -n "$app" ] || exit 0
  { openspot selection read "$app" && echo "title=Selected"; } | openspot attachment add
  ;;
```

### What the field says

These hold for `openspot.attachment.pick`, and for `show` of an `openspot.panel.open` source.

- While the source runs, the field says `Reading <app>…`. When it adds nothing, it says `Nothing to attach from <app>`.
- When it fails, or gives no answer in 3 seconds by default, the field shows why, such as
  `Openspot can't read Safari. Allow it in Openspot's settings.`
- A failure with a fix shows the fix as the first row while the field is empty. The fix is the `link=<url>` of an
  `error=` block, or of an `openspot` command that failed, such as `Allow Automation`, which opens Settings. The next
  Tab reads again.
- A failure with no fix gets the row `Open Settings`, which opens the source's page in Settings.

### Where a source shows

A source stays off the panel and out of the search. With a sheet of its own, through `"openspot.sheet.open"` or
`"openspot.sheet.text"`, it is also a card, as Files is.

People hide its chip on its page in Settings, or with `openspot setting set --spot <id> attachment false`, and `true`
shows it again. A hidden source runs no `openspot.attachment.pick` and no `show` at the open of the panel. Its spot
stays on.

## Hand on a row

A row with `url=`, `text=` or `file=` stands for that value. People select it and press Tab: the sheet closes, the
value shows as your spot's chip, and the list shows each action and spot that takes it. Return hands it on with the
row's title. Tab does nothing on a row that no spot on the panel takes.

## Next

- [Use another spot](other-spots.md)
- [spot.toml](../reference/spot-toml.md)
