# Take text from anywhere

A channel is a private address. Whatever a script, a server or a phone sends there comes to your spot at once, also while
the panel is closed. People make the channel and pick it in your spot's Settings, so your spot never holds a key.

Builds shows a notification for each text.

`builds.spot/spot.toml`:

```toml
main = "builds.sh"
title = "Builds"
icon = "hammer"

[settings]
channels = { type = "[channel]", title = "Channels", description = "Where your builds report." }

[on]
"openspot.channel.message" = true
```

`builds.spot/builds.sh`:

```sh
#!/bin/sh
. "$OPENSPOT_SH"
case "$1" in
  openspot.channel.message) openspot notify "$(value openspot.value)" ;;
esac
```

To try it, open the Settings of Builds, click Add a Channel, and copy its command from Settings › Channels:

```text
curl -d 'Build 214 passed' https://api.openspot.sh/channels/<address>
```

Your spot can also make its channel from a button of its own, with
[`channel add`](../reference/commands-keep.md#channel-add).

To take only some messages, give a regular expression in place of `true`, such as `"^Build "`.
[Events](../reference/protocol.md#events) lists what comes with a message, and says when one waits or comes twice.

## Answer a message

A sender may wait for an answer with `?wait`. Its message then has `input.openspot.wait`, the time until which it waits:

```text
$ curl -d 'Deploy 214?' 'https://api.openspot.sh/channels/<address>?wait'
approve
```

Answer it by its id, `input.openspot.message`, and its version, `input.openspot.version`, from that run or from a later press.
The version names the words people saw, so an answer never goes to words that changed since:

```sh norun
openspot channel answer "$message" --version "$version" --text "approve"
```

The first answer counts, and a later one fails. Openspot sends the answer until it arrives, so your spot has nothing to
retry; see [channel answer](../reference/commands-keep.md#channel-answer).

## Follow a message that changes

A sender may change its message, and your spot then gets `openspot.channel.message` again with the same id. When the sender
takes it back, your spot gets `openspot.channel.remove` with that id, if `[on]` lists it.

## See also

- [Send anything to your Mac](../use/send-to-your-mac.md) shows how people add a channel, and what stays private.
- [Send an alert](send-alerts.md) puts a question on the panel with no spot of your own.
