# Put what people work on in the field

When you open the panel over Clock, Clock Tab puts the time in the panel's field. Then Tab lists each spot and action
that takes the time, and Return hands it to one.

People open the panel over the app they work in. A source spot puts what they work on, such as the front tab, in the
field as an attachment. [Attach what people work on](attachments.md) builds an action that takes it.

## Give a value

Clock Tab is about as small as a source gets: one value, over one app. Like every source, it has `attachment` in its
`[uses]` and adds its value with `openspot attachment add`. A source runs in one of two ways:

- `"openspot.attachment.pick"` in `[on]` takes a regular expression of the front app's bundle ID. `"browsers"` takes
  each browser Openspot reads, and each that people add in [config.toml](../use/hand-to-a-spot.md). The attachment shows
  at once over a matching app, and the source runs when Tab first picks it while the panel is open. Use it for a slow
  read. It's the only way to tie a source to an app.
- `"openspot.panel.open" = true` runs `show` each time the panel opens, and the attachment shows once it adds a value.
  Use it for a quick read, such as the clipboard.

Clock Tab's `clock-tab.spot/spot.toml` ties it to Clock's bundle ID:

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

Clock Tab hands words. A source can also hand a link or a file. `openspot attachment add` takes the value as `text=`,
`url=` or `file=`. `title=` is the words under the field, and `app=` the app whose icon the attachment shows, as Clock
Tab gives them. To keep the attachment across opens of the panel, add `--for`.
[attachment add](../reference/commands-work.md#attachment-add) lists every argument, and when an attachment shows.

## Read what people work on

Clock Tab needs nothing from Clock to tell the time, but most sources read what's open in the app, such as the page in
a browser. [What people work on](../reference/commands-work.md) lists the commands that read it, such as
`openspot browser tab`. They take the app's bundle ID, which `openspot.attachment.pick` gets on stdin; see
[What each word gets](../reference/protocol.md#what-each-word-gets). Only `openspot front app` says which app is in
front, so an `openspot.panel.open` source runs it first, then the reader of that app.

## Report a slow or failed read

A read of another app can take a while, or macOS can refuse it. While your source reads, the field says so, and when it
fails, the field says why. To offer a fix, such as Allow Automation, give its `error=` a `link=`.
[attachment add](../reference/commands-work.md#attachment-add) says what the field shows.

## Choose where a source shows

A source stays off the panel and out of search. To give it a sheet, as Files does, name `"openspot.sheet.open"` or
`"openspot.sheet.text"` in `[on]`. People can hide its attachment; see
[attachment add](../reference/commands-work.md#attachment-add).

## Hand on an item

A source isn't the only spot that hands a value on. An item of any sheet can too.

Use an item with `url=`, `text=` or `file=` when it stands for that value, so people can hand it to another spot. Tab on
it closes the sheet, shows the value as your spot's attachment, and lists what takes it. Return hands it on with the
item's title. Tab does nothing when no spot on the panel takes it.

## See also

- [Attach what people work on](attachments.md) takes the value in an action of your spot.
- [Hand what you work on to a spot](../use/hand-to-a-spot.md) shows attachments from the side of people.
