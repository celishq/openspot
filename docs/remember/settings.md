# Settings people choose

You'll build a team clock that shows the time in one city. People pick the city in the spot's Settings, and Openspot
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

Open Team clock. It shows the time in Tokyo. Press `⌘,` on its card, and pick another city under City.

## How it works

Each run gets each setting on stdin after the inputs, such as `setting.zone=Asia/Tokyo`. Until someone picks a value,
it holds the `default`, and a setting with neither sends no line. [spot.toml](../reference/spot-toml.md) lists the keys
of a setting.

Each setting is a row of your spot's page in Settings, above its keys, with its `icon`, `title` and value, or Not set.
Each type has its own row:

- A `choice` is a menu of its `options`, and a `bool` a switch.
- A `secret`, such as an API key, is asked in Openspot's own form and kept in the Keychain. It never comes on stdin:
  your spot reads it with `openspot setting get <name>`, and any other spot or terminal gets `•••`.
- A `[file]` is a list of folders, with a remove button on each and Add Folder…. Any other list, such as `[url]`, has a
  field that adds a value and a button that removes the selected one. A list comes as one line for each value.
- Any other type is a field. Return keeps the value, and an empty field removes it.

`openspot setting change <name>` runs your script with the word `openspot.setting.change` and the setting's name as
`input.openspot.name`, for a setting that isn't a `secret` and has no `options`. Ask there, with `openspot folder pick`
or a [form](../act/forms.md), and keep the answer with `openspot setting set zone Europe/London`.

A `text` setting whose name is also one of your `[actions]`, such as Agenda's `calendars`, shows Choose… in place of a field, and
Choose… runs that change. A form it prints opens as a sheet of the Settings window, not in the panel. A form whose one field is a
choice sends each tick at once, as in the panel, and its Done closes it.

## Set up after an install

A spot that lists `openspot.spot.install` in `[on]` runs once with that word after an install, as
[Words Openspot calls](../reference/spot-toml.md#words-openspot-calls) says. Openspot only selects its card. An install
is a person's act, so this reaction may open a sheet, such as a page that asks for settings:

```text
openspot.spot.install) openspot spot open "$OPENSPOT_ID" && openspot route push setup ;;
```

## Write only to some folders

A spot writes only to its data folder and the temp folders. `files`, at the top of `spot.toml`, names the other folders
it writes to:

```toml
title = "Junk"
files = ["~/Library/Caches/Homebrew", "~/.npm/_cacache"]
```

It then writes to these folders and the Trash too. `files = ["~"]` lets it write anywhere. Only people change the list,
under Folders it writes to in its Settings. Your spot gets each folder as a `setting.files=` line. A spot with `files` doesn't take `stay = true`.

## Next

- [Keep your own data](data.md)
- [spot.toml](../reference/spot-toml.md)
