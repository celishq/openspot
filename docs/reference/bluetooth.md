# Bluetooth

`draft` · `openspot help bluetooth` prints this page.

```toml
title = "Lamp"
icon = "lightbulb"

[uses]
bluetooth = "Turns the lamp off and on."
```

```text
#!/bin/sh
lamp=867F4A51-4291-28FF-1E13-7417F6DBC2E8
power=932C32BD-0002-47A2-835A-A8D455B859DD
case "$1" in
  show) openspot bluetooth read "$lamp" "$power" | grep -q '^value=01$' && state=On || state=Off
        printf 'item=lamp\ntitle=%s\n' "$state" ;;
  press) openspot bluetooth write "$lamp" "$power=01" ;;
esac
```

`openspot bluetooth` reads and writes the values of Bluetooth LE devices, such as a lamp. Openspot holds the link, so a
spot needs no program of its own. Each call needs the use `bluetooth`, and macOS asks people once to let Openspot use
Bluetooth.

| Command                                                           | Does                                                              |
| ----------------------------------------------------------------- | ----------------------------------------------------------------- |
| `openspot bluetooth devices [--service <uuid>]... [--for <seconds>] [--json]` | Prints each device in reach: `item=` its id, `title=` its name and `signal=` in dBm. |
| `openspot bluetooth read [--json] <devices> <characteristic>...`  | Prints the value of each characteristic of each device as hex.    |
| `openspot bluetooth write [--json] <devices> <characteristic>=<hex>...` | Writes the bytes, and waits until the device confirms each write that it confirms. |

## Devices

A device is the id that `openspot bluetooth devices` prints, which macOS gives it on this Mac. `<devices>` is one id, or
several with a comma between them, and Openspot reaches them at the same time. `devices` looks for 3 seconds, or the
seconds of `--for`, 30 at most. `--service` keeps only the devices that advertise a service, such as
`--service 932C32BD-0000-47A2-835A-A8D455B859DD`. A device that is linked to another app or phone may not advertise.

## Values

A characteristic is its UUID, or its short form of 4 or 8 hex digits, such as `2A19`. A value is hex with two digits
for each byte, such as `01` or `fe`. `read` and `write` print one block for each value:

```ini
item=867F4A51-4291-28FF-1E13-7417F6DBC2E8/932C32BD-0002-47A2-835A-A8D455B859DD
device=867F4A51-4291-28FF-1E13-7417F6DBC2E8
characteristic=932C32BD-0002-47A2-835A-A8D455B859DD
value=01
```

A value that Openspot could not read or write has `failure=` with the reason in place of `value=`, and the call ends
with code 1 once it has printed every block. So one device that is off does not hide the answer of the others.

## The link

The first call to a device takes a second or two, since Openspot has to find it and link to it. Openspot keeps the link
for 30 seconds after the last call, so the calls that follow are fast, and then lets it go, so another app or a phone
can reach the device. A write waits 3 seconds for the device, then links again and tries once more. A characteristic that only takes
writes with no answer is written with no wait. The helper answers one call at a time, so a long `devices` holds the next call.

`write` changes a device, so it fails in a read, such as `show`. It works in `press`, in an action, in `schedule` and in
[the events of sleep and displays](../react/mac-events.md#act-when-the-mac-sleeps-or-a-display-changes).
