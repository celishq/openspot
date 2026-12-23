# Displays

`draft` · `openspot help display` names this page.

```toml
title = "Displays"
icon = "display.2"

[uses]
display = "Turns the display you pick off."
```

```sh
#!/bin/sh
. "$OPENSPOT_SH"
case "$1" in
  show) openspot display list | openspot_rows item title state | openspot_items ;;
  press) openspot display off "$(value openspot.item)" ;;
esac
```

`openspot display` lists the displays of the Mac and turns one off and on. A display that is off is as if its cable were
out: its windows move to another display, and macOS no longer lists it. Each call needs the use `display`.

| Command                          | Does                                                                         |
| -------------------------------- | ---------------------------------------------------------------------------- |
| `openspot display list [--json]` | Prints each display: `item=` its id, `title=` its name and `state=on` or `state=off`. |
| `openspot display off <id>`      | Turns a display off.                                                         |
| `openspot display on <id>`       | Turns on a display that Openspot turned off.                                 |

## What stays safe

- The last display that is on stays on, so `off` of it fails.
- Openspot keeps a record of each display it turned off, with its name, so `list` still shows it and `on` can bring it
  back. The record lasts through a quit of Openspot.
- Openspot turns each such display on again when it quits. A logout or a restart of the Mac does too.
- When a display does not come back, take its cable out and put it in again.

`off` and `on` change the Mac, so they fail in a read, such as `show`. A display that goes dark or lights raises
[`openspot.display.sleep` and `openspot.display.wake`](../react/mac-events.md#act-when-the-mac-sleeps-or-a-display-changes).
