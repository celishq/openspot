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

`openspot setting change <name>` runs your script with the word `openspot.setting.change` and the setting's name as
`input.openspot.name`, for a setting that isn't a `secret` and has no `options`. Ask there with a form of your own, and keep the
answer:

```text
openspot setting set zone Europe/London
```

`openspot folder pick` is one way to ask, for a folder. A [form](../act/forms.md) is another.

## Set up after an install

A spot that lists `openspot.spot.install` in `[on]` runs once with that word after people install it, at the times that
[Words Openspot calls](../reference/spot-toml.md#words-openspot-calls) names. Openspot selects its card and opens nothing more. An install
is a person's act, so this reaction may open a sheet or a form. A reaction to the Mac, a timer or a schedule never
does; see [What a reaction may do](../react/mac-events.md#what-a-reaction-may-do).

A spot with first steps opens itself with `openspot spot open "$OPENSPOT_ID"`, or any other spot, then shows them,
such as a page that asks for its settings:

```text
title = "Team clock"

[on]
"openspot.sheet.open" = true
"openspot.spot.install" = true
```

```text
#!/bin/sh
route=$(sed -n 's/^input.openspot.route=//p')
case "$1" in
  openspot.spot.install) openspot spot open "$OPENSPOT_ID" && openspot route push setup ;;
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
| `type`        | One of the [types](../reference/spot-toml.md#types), such as `text`, `choice` or `[file]`. Required. |
| `title`       | The name of its row in Settings. The setting's name with a capital first letter by default. |
| `default`     | The value until someone picks one.                                                         |
| `options`     | The values a `choice` offers.                                                              |
| `description` | What the setting is for.                                                                   |
| `icon`        | The icon of its row.                                                                       |

A setting's name can't be one of the [reserved words](../reference/spot-toml.md#reserved-words).

## Write only to some folders

A spot writes only to its data folder. A spot that cleans or moves files names the only other folders it writes to in
`files`, at the top of `spot.toml`:

```toml
title = "Junk"
files = ["~/Library/Caches/Homebrew", "~/.npm/_cacache"]
```

Your spot then writes to these folders and the Trash, and nowhere else outside its data folder. `files = ["~"]` lets it
write anywhere. Its Settings show the folders under Folders it writes to, where people add a folder or remove one; only
people change it. Your spot gets each folder on stdin, one `setting.files=` line each. A spot with
`files` doesn't take `stay = true`.

## Next

- [Keep your own data](data.md)
- [spot.toml](../reference/spot-toml.md)
