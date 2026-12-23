# Settings people choose

A setting is a choice people make once, such as their city or an API key. Declare it, and Openspot draws its row in
Settings, keeps the value and gives it to each run.

Team clock shows the time in the city you pick.

`clock.spot/spot.toml`:

```toml
main = "clock.sh"
title = "Team clock"
icon = "clock"

[settings]
zone = { type = "choice", title = "City", options = ["Asia/Tokyo", "Europe/London", "America/New_York"], default = "Asia/Tokyo" }
```

`clock.spot/clock.sh`:

```sh
#!/bin/sh
zone=$(sed -n 's/^setting.zone=//p')
case "$1" in
  show) printf 'item=time\ntitle=%s\ndetail=%s\n' "$(TZ="$zone" date +%H:%M)" "$zone" ;;
esac
```

![Team clock's sheet, with the time in Tokyo and Asia/Tokyo under it.](../images/team-clock.png)

Each setting comes on stdin, such as `setting.zone=Asia/Tokyo`. To pick another city, people press `⌘,` on the card.

The type of a setting decides its row, such as a menu for a `choice` or a list of folders for a `[file]`. A list sends one
line for each value. [`[settings]`](../reference/spot-toml.md#settings) lists every key and row.

## Keep a secret

Give an API key the type `secret`. Openspot keeps it in the Keychain and never sends it on stdin, so your spot reads it
with a command:

```sh
openspot setting get token
```

Only your spot gets the value; see [Who may call](../reference/spot-toml.md#who-may-call).

## Ask for a value yourself

When a text field can't take the value, ask for it in a [form](../act/forms.md) of your own. `openspot setting change <name>` runs your script with the word `openspot.setting.change` and the
setting's name as `input.openspot.name`. Keep the answer with:

```sh
openspot setting set zone Europe/London
```

To put Choose… on a `text` setting's row, give one of your `[actions]` its name;
[setting change](../reference/commands-keep.md#setting-change) says what it runs.

## See also

- [Keep a list in Settings](a-list-in-settings.md) shows a list that your spot makes.
- [Keep your own data](data.md) keeps what your spot makes, not what people choose.
- [Ask for details in a form](../act/forms.md) asks for a value each time an action runs.
