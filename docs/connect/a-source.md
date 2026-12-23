# Put what people work on in the field

An attachment comes from a source: a spot that reads what people work on in the app in front, and puts it beside the
search field. Openspot comes with sources for the app in front, the clipboard and new files, and you can write one for any
other app.

Clock Tab puts the time in the field when you open the panel over Clock.

`clock-tab.spot/spot.toml`:

```toml
main = "clock-tab.sh"
title = "Clock Tab"
places = ["attachment"]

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

## Give a value

A source adds its value with `openspot attachment add`, as `text=`, `url=` or `file=`.
[attachment add](../reference/commands-work.md#attachment-add) lists every argument. A source runs in one of two ways:

- `"openspot.attachment.pick"` takes a regular expression of the front app's bundle ID, or `"browsers"` for each browser
  Openspot reads and each that people add. The attachment shows at once over a matching app, and the source runs when Tab first picks it. Use
  it for a slow read. It's the only way to tie a source to an app.
- `"openspot.panel.open" = true` runs `show` each time the panel opens, and the attachment shows once it adds a value.
  Use it for a quick read, such as the clipboard.

## Read what people work on

[What people work on](../reference/commands-work.md) lists the commands that read an app, such as `openspot browser tab`.
They take the app's bundle ID, which `openspot.attachment.pick` gets as `input.openspot.value`. A source that runs on
`openspot.panel.open` asks `openspot front app` first.

When macOS refuses the read, the field says why. To offer a fix, such as Allow Automation, print `link=` with its address,
print why on stderr, and exit with 1. A failed `openspot` command prints both for you, so pass on its output and its exit
code.

## Give your source a sheet

A source stays off the panel and out of search. To give it a sheet and a card, as Files does, name `"openspot.sheet.open"`
or `"openspot.sheet.text"` in `[on]`, and set `places = ["card", "attachment"]`.

## Hand on an item

Any sheet can hand a value on, not only a source. Tab on an item with `url=`, `text=` or `file=` closes the sheet, shows the
value as your spot's attachment, and lists what takes it. Tab does nothing when no spot on the panel takes it.

## See also

- [Attach what people work on](attachments.md) takes the value in an action of your spot.
- [Hand what you work on to a spot](../use/hand-to-a-spot.md) shows attachments from the side of people.
