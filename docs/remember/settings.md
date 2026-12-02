# Settings people choose

You'll build a team clock that shows the time in one city. People pick the city in the spot's Settings, and Openspot
remembers it for you.

## Make the spot

`clock.spot/spot.toml` declares the setting:

```toml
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
switch. A `[file]` is a list of folders, with a button that removes each one and Add Folder…, which picks another; your spot gets one line for each. Any other type is a field: people type the value, and Return keeps it. An empty field removes the value.

`openspot setting change <name>` runs your script with the setting's name as its word, for a setting that isn't a
`secret` and has no `options`. Ask there with a form of your own, and keep the answer:

```text
openspot setting set zone Europe/London
```

`openspot folder pick` is one way to ask, for a folder. A [form](../act/forms.md) is another.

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
| `type`        | `text`, `number`, `bool`, `date`, `duration`, `url`, `file`, `secret` or `choice`. Required. |
| `title`       | The name of its row in Settings. The setting's name with a capital first letter by default. |
| `default`     | The value until someone picks one.                                                         |
| `options`     | The values a `choice` offers.                                                              |
| `description` | What the setting is for.                                                                   |
| `icon`        | The icon of its row.                                                                       |
| `writes`      | On a `[file]` setting, `true` makes its folders the only ones your spot writes to.          |

## Write only to the folders people choose

A spot writes only to its data folder, unless `uses` names `files`, which lets it write anywhere. A spot that cleans or
moves files needs less: the folders it works in. Name them in a `[file]` setting with `writes`:

```toml
[settings]
folders = { type = "[file]", title = "Folders to clean", writes = true, default = ["~/Library/Caches/Homebrew", "~/.npm/_cacache"] }
```

Your spot can then write to each folder of the list and to the Trash, and nowhere else outside its data folder. Its
Settings show the folders, say that it writes only to them, and let people add a folder or remove one. Once people
remove every folder, the list stays empty, and your spot writes to none. Your spot gets the folders on stdin as it gets
any list, one `setting.folders=` line for each.

Only people change the list: `openspot setting set` from a spot refuses it. A spot has one such list, and takes neither
`files` in `uses` nor `stay = true` beside it.


## Next

- [Keep your own data](data.md)
- [spot.toml](../reference/spot-toml.md)
