# Settings people choose

A setting is a choice people make in your spot's Settings, such as a city, and Openspot keeps it from one run to the
next.

Your spot gets a setting in one of two ways. When you declare it in `spot.toml`, Openspot draws its row and sends its
value on each run. When a row isn't enough, such as when people pick a folder, your script asks and keeps the answer.

## Declare a setting

Use a setting for a choice that changes what your spot does, and that people make once. Team clock shows the time in
one city. Declare the city as a setting:

```toml
main = "clock.sh"
title = "Team clock"
icon = "clock"

[settings]
zone = { type = "choice", title = "City", options = ["Asia/Tokyo", "Europe/London", "America/New_York"], default = "Asia/Tokyo" }
```

```sh
#!/bin/sh
zone=$(sed -n 's/^setting.zone=//p')
case "$1" in
  show) printf 'item=time\ntitle=%s\ndetail=%s\n' "$(TZ="$zone" date +%H:%M)" "$zone" ;;
esac
```
![Team clock's sheet, with the time in Tokyo and Asia/Tokyo under it.](../images/team-clock.png)

Each run gets each setting on stdin after the inputs, such as `setting.zone=Asia/Tokyo`. Until people pick a value, it
holds its `default`, so Team clock shows the time in Tokyo. A setting with neither sends no line. To pick another city, people press `⌘,` on the card and
choose one under City. [`[settings]`](../reference/spot-toml.md#settings) lists every key.

## Choose the row of each setting

Each setting is a row on your spot's page in Settings, above its keys. The row shows its `icon`, its `title` and its
value, or Not set. The type of a setting decides its row:

- A `choice` draws a menu of its `options`, and a `bool` draws a switch.
- A `[file]` draws a list of folders, with a remove button on each and Add Folder….
- Any other list, such as `[url]`, draws a text field that adds a value and a button that removes the selected one.
  Your spot gets one line for each value.
- Any other type draws a text field. Return keeps the value, and an empty field removes it.

[Types](../reference/spot-toml.md#types) lists every type.

## Keep a secret

Use a `secret` for a value nobody else should see, such as an API key. Openspot asks for it in its own form and keeps it
in your Keychain. It never sends a secret on stdin, so your spot reads it with a command:

```sh
openspot setting get token
```

Your spot gets the value. Any other spot or a terminal gets `•••`.

## Ask for a value yourself

Use this when a text field can't take the value, such as a folder that people pick. `openspot setting change <name>`
runs your script with the word `openspot.setting.change` and the setting's name as `input.openspot.name`. It works for
a setting that isn't a `secret` and has no `options`.

Ask there, with `openspot folder pick` or a [form](../act/forms.md), and keep the answer:

```sh
openspot setting set zone Europe/London
```

When a `text` setting has the name of one of your `[actions]`, such as Agenda's `calendars`, its row shows Choose… in
place of a text field. Choose… runs that change, and its form opens as a sheet of the Settings window. A form whose one
field is a choice sends each tick at once, and Done closes it.

## Set up after an install

Use this to ask for settings as soon as people install your spot. A spot that lists `openspot.spot.install` in `[on]`
runs once with that word after an install. People install a spot themselves, so this run may open a sheet:

```text
openspot.spot.install) openspot spot open "$OPENSPOT_ID" && openspot route push setup ;;
```

Without such a run, Openspot only selects your card. [After an install](../reference/spot-toml.md#after-an-install) says
which installs send the word.

## Write only to some folders

A spot writes only to its data folder and the temp folders. Use `files`, at the top of `spot.toml`, when your spot must
write to other folders, such as caches it cleans:

```toml
title = "Junk"
files = ["~/Library/Caches/Homebrew", "~/.npm/_cacache"]
```

The spot can then write to these folders and the Trash, and `files = ["~"]` lets it write anywhere. Only people change
the list, under Folders it writes to in its Settings. Your spot gets each folder as a `setting.files=` line. A spot with
`files` can't use `stay = true`.

## See also

- [Keep your own data](data.md) keeps what your spot makes, not what people choose.
- [Ask for details in a form](../act/forms.md) asks for a value each time an action runs.
- [spot.toml](../reference/spot-toml.md#settings) has every key of a setting.
