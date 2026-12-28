# config.toml

Openspot keeps your choices in `~/.config/openspot/config.toml`. Settings writes most of them for you, and Openspot reads
the file again when you save it. A value it can't read stays in the file until you choose another, in Settings or here.
When `config.toml` is a link, such as into a folder of dotfiles, Openspot changes the file it names.

## Top-level keys

| Key               | Is                                                                                   |
| ----------------- | ------------------------------------------------------------------------------------ |
| `panel-key`       | The shortcut that opens the panel. `ctrl+space` by default.                          |
| `fix-key`         | The shortcut that undoes or fixes what a toast says. `cmd+option+o` by default.      |
| `restore-within`  | How long the panel keeps your place: `30 seconds`, `90 seconds` (the default), `5 minutes` or `1 hour`. |
| `undo-within`     | How long a deletion waits: `5 seconds` (the default), `10 seconds`, `20 seconds` or `30 seconds`. |
| `sound`           | The sound of a notification that asks for one: `None`, a macOS sound such as `Glass` (the default), or the full path of an audio file. |
| `sound-repeat`    | How often it plays: `Once` (the default) or `Until Clicked`.                         |
| `theme`           | The name of the theme in use.                                                        |
| `columns`         | The width of the panel: `4`, `6` or `8`.                                             |
| `setup`           | The name of the setup in use.                                                        |
| `search-order`    | The ids of the spots whose items come first in the search. `*` stands for every other spot. |
| `registries`      | More domains that confirm a handle; see [Servers](#servers).                         |
| `channels-server` | The server that takes the messages of a new channel; see [Servers](#servers).        |

The search order is this until you change it:

```toml
search-order = ["links", "snippets", "shortcuts", "*", "openspot/settings", "openspot/timeline", "openspot/make", "openspot/store"]
```

A match in a title shows above a match in a subtitle or a keyword, whatever the order.

## Spots

A `[[spots]]` table holds where one spot shows. This one keeps Notes out of the search, and turns its slash command `/note` into
`/n`:

```toml
[[spots]]
id = "notes"
search = false
commands = { note = "n" }
```

| Key            | Is                                                                                      |
| -------------- | --------------------------------------------------------------------------------------- |
| `id`           | The spot. Always needed.                                                                |
| `panel`        | Whether it's on the panel.                                                              |
| `size`         | The size of its card, such as `"wide"`.                                                 |
| `places`       | The row and the column of its card for each width of the panel, such as `{ 4 = "0 2" }`. |
| `search`       | Whether the search finds the spot and its items.                                        |
| `search-items` | Whether the search finds its items.                                                     |
| `menubar`      | Whether it shows in the menu bar.                                                       |
| `attachment`   | `false` keeps what it reads out of the search field.                                    |
| `menu`         | `false` keeps its actions out of context menus.                                         |
| `desktop`      | Its card on the desktop, such as `{ on = true, front = true, size = "wide" }`: whether it shows, whether it's in front of your windows, and its size when it differs from the panel. Openspot adds its `place` when you move it. |
| `key`          | The key that presses it while the panel is open.                                        |
| `commands`     | The new name of each slash command. An empty name, `""`, removes the command.           |

## Shortcuts, settings and actions

| Table          | Holds                                                                                   |
| -------------- | --------------------------------------------------------------------------------------- |
| `[[keys]]`     | A shortcut of a spot: its `spot` and its `key`, such as `"ctrl+option+k"`, `"option"` for a tap, or `"shake"`. It opens the spot's float, or its sheet with `open = true`, or runs the action that `command` names. |
| `[[settings]]` | A setting of a spot: its `spot`, `key` and `value`.                                     |
| `[[actions]]`  | An action you added, changed or removed: its `spot`, `id`, `title`, `icon`, `value` and `removed`. |
| `[[wallpapers]]` | The wallpaper of the setup on one display: the `display` and the path of the `picture`. Openspot writes it when Setups keeps wallpapers. |

These tables, the spots, the theme and the columns belong to the setup in use. Every other setup is a file of its own in the
`setups` folder beside `config.toml`.

## Aliases and hidden items

`[aliases]` gives a word to a spot, or to the item of a spot whose `run` it names. `[[search-hidden]]` keeps one item out of the
search. The [`alias`](commands-panel.md#alias-add) and [`search`](commands-panel.md#search-hide) commands write both.

```toml
[aliases]
cal = { spot = "calculator" }
```

## Action order

`[action-order]` gives the order of the actions on each type of thing: `image`, `video`, `audio`, `text`, `link`, `color`, `file`,
`folder` or `spot`. `*` stands for every other action, and a kind of file with no line of its own, such as `image`, uses the line of `file`:

```toml
[action-order]
file = ["openspot/things.file", "openspot/things.reveal", "openspot/things.path", "openspot/things.open", "openspot/things.paste", "*"]
link = ["openspot/things.url", "openspot/things.link", "*"]
```

## Browsers

Openspot reads the tabs of Safari, Safari Technology Preview, Google Chrome, Google Chrome Canary, Arc, Brave, Microsoft Edge,
Vivaldi and Opera. To read another browser, add its bundle ID and its family, `chromium` or `safari`:

```toml
[browsers]
"company.thebrowser.dia" = "chromium"
"com.kagi.kagimacOS" = "safari"
```

A line for a browser that Openspot already reads changes its family.

## Servers

Settings › Servers shows each server that Openspot reaches, and changes all of them but the default store.

- `registries` confirm a handle, after the default, `openspot.sh`. A handle typed without a domain takes the default.
- `[[stores]]` adds a store by its `relay` and its `blossom` server. With `default = true`, it replaces Openspot's own.
- `channels-server` is an `https` address, or `http` on `localhost`. A channel stays on the server it was made on.
- `[[servers]]` is a spot server: its `host`, and `authorize = true` when its reads are authorized as you.
  [`server add`](commands-spots.md#server-add) writes it.

```toml
registries = ["handles.example.com"]

[[stores]]
relay = "wss://relay.example.com"
blossom = "https://blossom.example.com"
```

A server that the environment sets, such as with `OPENSPOT_RELAY`, wins over the file.
