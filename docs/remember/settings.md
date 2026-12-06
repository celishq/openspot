# Settings people choose

You'll build Team clock, which shows the time in one city. People pick the city in the spot's Settings, and Openspot
remembers it.

## Make the spot

`clock.spot/spot.toml` declares the setting:

```toml
main = "clock.sh"
title = "Team clock"
icon = "clock"

[settings]
zone = { type = "choice", title = "City", options = ["Asia/Tokyo", "Europe/London", "America/New_York"], default = "Asia/Tokyo" }
```

`clock.spot/clock.sh` reads it:

```sh
#!/bin/sh
zone=$(sed -n 's/^setting.zone=//p')
case "$1" in
  show) printf 'item=time\ntitle=%s\ndetail=%s\n' "$(TZ="$zone" date +%H:%M)" "$zone" ;;
esac
```
![Team clock's sheet, with the time in Tokyo and Asia/Tokyo under it.](../images/team-clock.png)

Open Team clock. It shows the time in Tokyo. Press `⌘,` on its card, and pick another city under City.

## How it works

Each run gets each setting on stdin after the inputs, such as `setting.zone=Asia/Tokyo`. Until someone picks a value,
it holds its `default`, and a setting with neither sends no line. [spot.toml](../reference/spot-toml.md) lists its keys.

Each setting is a row on your spot's page in Settings, above its keys, with its `icon`, `title` and value, or Not set.
Each type has its own row:

- A `choice` is a menu of its `options`. A `bool` is a switch.
- A `secret`, such as an API key, is asked for in Openspot's own form, kept in your Keychain and never sent on stdin.
  Your spot reads it with `openspot setting get <name>`, and any other spot or terminal gets `•••`.
- A `[file]` is a list of folders, with a remove button on each and Add Folder…. Any other list, such as `[url]`, has a
  text field that adds a value and a button that removes the selected one. A list comes as one line for each value.
- Any other type is a text field. Press Return to keep the value. An empty field removes it.

`openspot setting change <name>` runs your script with the word `openspot.setting.change` and the setting's name as
`input.openspot.name`, for a setting that isn't a `secret` and has no `options`. Ask there, with `openspot folder pick`
or a [form](../act/forms.md), and keep the answer with `openspot setting set zone Europe/London`.

A `text` setting whose name is also one of your `[actions]`, such as Agenda's `calendars`, shows Choose… in place of a
text field, and Choose… runs that change. Its form opens as a sheet of the Settings window, not in the panel. A form
whose one field is a choice sends each tick at once, as in the panel, and Done closes it.

## Set up after an install

A spot that lists `openspot.spot.install` in `[on]` runs once with that word after an install, as
[Words Openspot calls](../reference/spot-toml.md#words-openspot-calls) says. Openspot only selects its card. An install
is a person's act, so this reaction may open a sheet, such as one that asks for settings:

```text
openspot.spot.install) openspot spot open "$OPENSPOT_ID" && openspot route push setup ;;
```

## Write only to some folders

A spot writes only to its data folder and the temp folders. `files`, at the top of `spot.toml`, names other folders it
writes to:

```toml
title = "Junk"
files = ["~/Library/Caches/Homebrew", "~/.npm/_cacache"]
```

The spot can then write to these folders and the Trash. `files = ["~"]` lets it write anywhere. Only people change the
list, under Folders it writes to in its Settings. Your spot gets each folder as a `setting.files=` line. A spot with
`files` can't use `stay = true`.

## Next

- [Keep your own data](data.md)
- [spot.toml](../reference/spot-toml.md)
