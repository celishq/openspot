# Settings people choose

A setting is a choice people make once, such as their city or an API key, and your spot reads on each run. Declare it,
and Openspot draws its row in Settings and keeps the value.

The examples on this page come from Team clock, a spot that shows the time in the city you pick.

## Declare a setting

Use a setting for a choice that changes what your spot does, and that people make once. Team clock declares the city
as a setting:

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

Each run gets each setting on stdin, such as `setting.zone=Asia/Tokyo`. Until people pick a value, it
holds its `default`, so Team clock shows the time in Tokyo. To pick another city, people press `⌘,` on the card and
choose one under City. [`[settings]`](../reference/spot-toml.md#settings) lists every key.

## Choose the row of each setting

Each setting is a row on your spot's page in Settings, above its keys. The row shows its `icon`, its `title` and its
value, or Not set. The type of a setting decides how the row looks, which is why City shows as a menu:

- A `choice` draws a menu of its `options`, and a `bool` draws a switch. With `pictures`, a `choice` draws a picture of
  each option, which suits a look, and the picked one stands at the top of your spot's page.
- A `[file]` draws a list of folders, with a remove button on each and Add Folder….
- Any other list, such as `[url]`, draws a text field that adds a value and a button that removes the selected one.
  Your spot gets one line for each value.
- A `[channel]` draws a list of the channels people picked; see [Take text from anywhere](../connect/channels.md).
- An `[item]` draws a section of rows that your spot gives; see [Keep a list of your own](#keep-a-list-of-your-own).
- Any other type draws a text field. Return keeps the value, and an empty field removes it.

[Types](../reference/spot-toml.md#types) lists every type.

## Keep a secret

Use a `secret` for a value nobody else should see, such as an API key. Openspot asks for it in its own form, and never
sends it on stdin, so your spot reads it with a command:

```sh
openspot setting get token
```

Only your spot gets the value; see [Who may call](../reference/spot-toml.md#who-may-call).

## Ask for a value yourself

Use this when a text field can't take the value, such as a folder that people pick. `openspot setting change <name>`
runs your script with the word [`openspot.setting.change`](../reference/protocol.md#when-each-word-comes) and the
setting's name as `input.openspot.name`.

Ask there, with `openspot folder pick` or a [form](../act/forms.md), and keep the answer:

```sh
openspot setting set zone Europe/London
```

When a `text` setting has the name of one of your `[actions]`, such as Agenda's `calendars`, its row shows Choose…,
which runs that change; see [setting change](../reference/commands-keep.md#setting-change).

## Keep a list of your own

Use an `[item]` setting for a list that your spot makes and keeps, such as the senders that may reach it, each made by a
server. Your Settings page then shows a table of rows that your spot gives, with + and − under it.

Senders keeps a name on each line of a file, and declares the list with an action of the same name:

```toml
title = "Senders"
icon = "paperplane"

[settings]
senders = { type = "[item]", title = "Senders", description = "Each sender may send you alerts." }

[actions.senders]

[actions.add]

[actions.remove]
```

```sh
#!/bin/sh
in=$(cat)
file="$OPENSPOT_DATA/senders"
touch "$file"
case "$1" in
  senders)
    printf 'box=list\nrole=list\nnew=add\n\n'
    printf 'button=add\ntitle=Add a Sender…\nscope=spot\n\n'
    printf 'button=remove\ntitle=Remove\nshortcut=cmd+backspace\nscope=item\nconfirm=Removing the sender.\n\n'
    while read -r name; do printf 'item=%s\nparent=list\ntitle=%s\nicon=paperplane\n\n' "$name" "$name"; done < "$file"
    ;;
  add)
    { cat "$file"; echo "Sender $(($(wc -l < "$file") + 1))"; } > "$file.new"
    mv "$file.new" "$file"
    ;;
  remove)
    name=$(printf '%s\n' "$in" | sed -n 's/^input\.openspot\.item=//p')
    grep -vx "$name" "$file" > "$file.new"
    mv "$file.new" "$file"
    ;;
esac
```

Openspot runs `senders` when people open the page, and shows a row for each item. + runs `add`, which may ask for a
name in a [form](../act/forms.md). − or `⌘⌫` on the selected row shows Removing the sender., and once the time to undo
ends, runs `remove` with the row's item. After each, Openspot runs `senders` again.
The two actions have no `title` in `spot.toml`, since an action with one is also a command of the search and gets a
shortcut under Open It.
[`[item]`](../reference/spot-toml.md#item-the-rows-your-spot-gives) says what else reads the rows again.

## Set up after an install

Use this to ask for settings as soon as people install your spot. A spot that lists `openspot.spot.install` in `[on]`
runs once with that word after an install. People install a spot themselves, so this run may open a sheet:

```sh norun
openspot.spot.install) openspot spot open "$OPENSPOT_ID" && openspot route push setup ;;
```

Without such a run, Openspot only selects your card. [After an install](../reference/protocol.md#after-an-install) says
which installs send the word.

## Reach only some folders

A spot reads and writes only its own folder, its data folder, the temp folders and what people give it. Use `files`, at the top of `spot.toml`, when your spot must
reach other folders, such as caches it cleans:

```toml
title = "Junk"
files = ["~/Library/Caches/Homebrew", "~/.npm/_cacache"]
```

The spot can then read and write these folders, and people see them when they add your spot.
[The sandbox](../reference/sandbox.md) says what else they open. Only people change the list, in your spot's Settings; see [setting set](../reference/commands-keep.md#setting-set).
[`files`](../reference/spot-toml.md#files) says how your spot gets it.

## See also

- [Keep your own data](data.md) keeps what your spot makes, not what people choose.
- [Ask for details in a form](../act/forms.md) asks for a value each time an action runs.
- [spot.toml](../reference/spot-toml.md#settings) has every key of a setting.
