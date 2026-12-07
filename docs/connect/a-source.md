# Put what people work on in the field

People open the panel over the app they work in. A source spot puts what they work on, such as the front tab, in the
field as an attachment. Then Tab lists each spot and action that takes it, and Return hands it to one;
[Attach what people work on](attachments.md) builds such an action.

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

## Choose what the attachment holds

`openspot attachment add` takes these arguments:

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

## Read what people work on

[What people work on](../reference/commands.md#what-people-work-on) lists the commands that read it, such as
`openspot browser tab`. They take the app's bundle ID, which `openspot.attachment.pick` gets as `input.openspot.value`.
Only `openspot front app` says which app is in front, so an `openspot.panel.open` source runs it first, then the reader
of that app.

## Report a slow or failed read

For `openspot.attachment.pick`, and for `show` of an `openspot.panel.open` source:

- While it runs, the field says `Reading <app>…`. When it adds nothing, it says `Nothing to attach from <app>`.
- When it fails, or gives no answer in 3 seconds by default, the field says why. While the field is empty, the first
  item is the fix: the `link=` of its `error=` or of a failed `openspot` command, such as Allow Automation, or else Open
  Settings at the source's page. The next Tab reads again.

## Choose where a source shows

A source stays off the panel and out of search, unless `"openspot.sheet.open"` or `"openspot.sheet.text"` gives it a
sheet, as Files does. People hide its attachment in its Settings, or with
`openspot setting set --spot <id> attachment false`; `true` shows it again. A hidden source runs nothing when the panel
opens, and its spot stays on.

## Hand on an item

Use an item with `url=`, `text=` or `file=` when it stands for that value, so people can hand it to another spot. Tab on
it closes the sheet, shows the value as your spot's attachment, and lists what takes it. Return hands it on with the
item's title. Tab does nothing when no spot on the panel takes it.

## See also

- [Attach what people work on](attachments.md) takes the value in an action of your spot.
- [Hand what you work on to a spot](../use/hand-to-a-spot.md) shows attachments from the side of people.
