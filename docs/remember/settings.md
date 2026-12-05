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

Openspot sends each setting on stdin with every run, after the inputs:

```ini
setting.zone=Asia/Tokyo
```

Until someone picks a value, the line holds the `default`. A setting with no value and no default sends no line.
`[settings]` in [spot.toml](../reference/spot-toml.md) lists the keys of a setting.

Each setting is a row of your spot's page in Settings, above its keys, with its `icon`, its `title` and its value,
its `default`, or Not set. Each type has its own row:

- A `choice` is a menu of its `options`, and a `bool` a switch.
- A `secret` is asked in Openspot's own form.
- A `[file]` is a list of folders. A button removes each one, and Add Folder… picks another.
- Any other list, such as `[url]`, is a list of values. A field adds one, and a button removes the selected one. Your
  spot gets one line for each value.
- Any other type is a field. Return keeps the value, and an empty field removes it.

`openspot setting change <name>` runs your script with the word `openspot.setting.change` and the setting's name as
`input.openspot.name`, for a setting that isn't a `secret` and has no `options`. Ask there, with `openspot folder pick`
or a [form](../act/forms.md), and keep the answer with `openspot setting set zone Europe/London`.

## Set up after an install

A spot that lists `openspot.spot.install` in `[on]` runs once with that word after people install it, as
[Words Openspot calls](../reference/spot-toml.md#words-openspot-calls) says. Openspot selects its card and opens nothing
more. An install is a person's act, so this reaction may open a sheet or a form.

A spot with first steps opens itself, or any other spot, then shows them, such as a page that asks for its settings:

```text
openspot.spot.install) openspot spot open "$OPENSPOT_ID" && openspot route push setup ;;
```

## Keep a secret

A setting such as `key = { type = "secret", title = "API key" }` is kept in the Keychain and never comes on stdin.
Your spot reads it with `openspot setting get key`. Any other spot, and any terminal, gets `•••`.

## Write only to some folders

A spot writes only to its data folder and the temp folders. A spot that cleans or moves files names the other folders
it writes to in `files`, at the top of `spot.toml`:

```toml
title = "Junk"
files = ["~/Library/Caches/Homebrew", "~/.npm/_cacache"]
```

Your spot then writes to these folders and the Trash too, and nowhere else. `files = ["~"]` lets it write anywhere.
Its Settings show the folders under Folders it writes to. Only people add or remove one there. Your spot gets each
folder on stdin, as one `setting.files=` line. A spot with `files` doesn't take `stay = true`.

## Next

- [Keep your own data](data.md)
- [spot.toml](../reference/spot-toml.md)
