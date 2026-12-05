# Settings people choose

You'll build a team clock that shows the time in one city. People pick the city in the spot's Settings, and Openspot
remembers it for you.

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

Open Team clock. It shows the time in Tokyo, with Asia/Tokyo under it. Press `⌘,` on its card to open Settings
at Team clock, and pick another city under City.

## How it works

Openspot sends each setting on stdin with every run, after the inputs:

```ini
setting.zone=Asia/Tokyo
```

Until someone picks a value, the line holds the `default`. A setting with no value and no default sends no line.

People find your settings on your spot's page in Settings, above its keys. Each row shows the setting's `icon`, its
`title` and its value, its `default` until people pick one, or Not set.

Openspot asks for a `choice` itself, with a menu of its `options`, and for a `secret` in its own form. A `bool` is a
switch. A `[file]` is a list of folders, with a button that removes each one and Add Folder…, which picks another. Any other list, such as `[url]`, is a list of values, with a field that adds one and a button that removes the selected one. Your spot gets one line for each value of a list. Any other type is a field: people type the value, and Return keeps it. An empty field removes the value.

`openspot setting change <name>` runs your script with the setting's name as its word, for a setting that isn't a
`secret` and has no `options`. Ask there with a form of your own, and keep the answer:

```text
openspot setting set zone Europe/London
```

`openspot folder pick` is one way to ask, for a folder. A [form](../act/forms.md) is another.

A setting whose value only your own form picks, such as a list of ids, takes the type `form`. Its row in Settings shows
Choose…, which opens your spot and runs your script with the setting's name, as `openspot setting change` does. Its value
is a text.

## Set up after an install

A spot that lists `spot.install` in `[on]` runs once with that word after people install it, at the times that
[`spot.install`](../reference/spot-toml.md#events) names. Openspot selects its card and opens nothing more. A spot
with first steps opens itself with `openspot spot open "$OPENSPOT_ID"`, or any other spot, then shows them, such as a
page that asks for its settings:

```toml
title = "Team clock"
pages = ["setup"]

[on]
"sheet.open" = true
"spot.install" = true
```

```sh
#!/bin/sh
route=$(sed -n 's/^input.route=//p')
case "$1" in
  spot.install) openspot spot open "$OPENSPOT_ID" && openspot route push setup ;;
  show)
    if [ "$route" = setup ]; then printf 'item=city\ntitle=Press ⌘, to pick your city\n'
    else printf 'item=time\ntitle=%s\n' "$(date +%H:%M)"; fi ;;
esac
```

## Keep a secret

A key for a web service is a `secret`:

```toml
[settings]
key = { type = "secret", title = "API key" }
```

Openspot asks for it in its own form and keeps it in the Keychain. A secret never comes on stdin. Your spot reads it
with a command:

```text
openspot setting get key
```

Only your own spot gets the value. Any other spot, and any terminal, gets `•••`.

## The keys of a setting

| Key           | Is                                                                                         |
| ------------- | ------------------------------------------------------------------------------------------ |
| `type`        | `text`, `number`, `bool`, `date`, `duration`, `url`, `file`, `secret`, `choice` or `form`. Required. |
| `title`       | The name of its row in Settings. The setting's name with a capital first letter by default. |
| `default`     | The value until someone picks one.                                                         |
| `options`     | The values a `choice` offers.                                                              |
| `description` | What the setting is for.                                                                   |
| `icon`        | The icon of its row.                                                                       |

## Write only to some folders

A spot writes only to its data folder, unless `uses` names `files`, which lets it write anywhere. A spot that cleans or
moves files needs only the folders it works in. Name them in `writes`, at the top of `spot.toml`:

```toml
title = "Junk"
writes = ["~/Library/Caches/Homebrew", "~/.npm/_cacache"]
```

Your spot then writes to these folders and the Trash, and nowhere else outside its data folder. Its Settings show the
folders under Folders it writes to, where people add a folder or remove one; only people change it. Your spot gets each
folder on stdin, one `setting.writes=` line each. A spot with `writes` takes neither `files` in `uses` nor `stay = true`.

## Next

- [Keep your own data](data.md)
- [spot.toml](../reference/spot-toml.md)
