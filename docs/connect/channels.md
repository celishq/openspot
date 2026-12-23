# Take text from anywhere

A channel is a private address. Whatever a script, a server or a phone sends there comes to your spot at once, also while
the panel is closed. The person makes the channel and picks it in your spot's Settings, so your spot never holds a key.

## Hear a channel

Declare a `[channel]` setting, and list the event `openspot.channel.message`. Builds shows a notification for each text:

```toml
main = "builds.sh"
title = "Builds"
icon = "hammer"

[settings]
channels = { type = "[channel]", title = "Channels", description = "Where your builds report." }

[on]
"openspot.channel.message" = true
```

```sh
#!/bin/sh
in=$(cat)
case "$1" in
  openspot.channel.message)
    text=$(printf '%s\n' "$in" | sed -n 's/^input\.openspot\.value=//p')
    openspot notify "$text"
    ;;
esac
```

The person opens the Settings of Builds, clicks Add a Channel, and copies its command from Settings › Channels:

```text
curl -d 'Build 214 passed' https://api.openspot.sh/channels/<address>
```

- A `[channel]` setting counts as reading, so the [level](../../TRUST.md) of a spot that also sends to a site is Shares Your Data.
- Several spots may take one channel. Each of them gets every message.
- A regular expression in place of `true` picks the messages by their text, such as `"^Build "`.
- Each message starts a run of its own, also while an earlier one goes on.
- A spot that the person put in the spots folder by hand takes no message until they allow it, as with a
  [schedule](../react/on-a-schedule.md#run-at-set-times). While no other spot takes the message, Openspot holds it.
  A spot allowed later doesn't get what another spot took.
- A message comes again when Openspot quits before your run ends, so a run may see one twice, with the same version.
- The log of a spot that takes channels keeps the time and the result of each run, and none of its input, its frames or its
  errors.

[What each word gets](../reference/protocol.md#what-each-word-gets) lists the inputs.

## Answer a message

A sender may wait for an answer with `?wait`. Its message then has `input.openspot.wait`, the time until which it waits.
Answer it by its id and its version, from that run or from a later press. The version is the `input.openspot.version` that came with
the words people saw, so an answer never goes to words that changed since:

```sh norun
openspot channel answer "$message" --version "$version" --text "approve"
```

The first answer counts. A later one fails and says that the message has its answer. Openspot keeps the
answer and sends it until it arrives, so your spot has nothing to retry. When it comes too late, a notification says so.

```text
$ curl -d 'Deploy 214?' 'https://api.openspot.sh/channels/<address>?wait'
approve
```

## When a message changes or goes

- A sender may change its message. Your spot gets `openspot.channel.message` again, with the same `input.openspot.message`.
- When a sender takes its message back, your spot gets `openspot.channel.remove` with that id.

## What the server sees

The server locks each text for the channel's key as it comes, and keeps only the locked copy until your Mac takes it. The
key never leaves the Mac, so nobody can read what waits there. Cloudflare, which delivers an email, logs its sender, its address and its subject for about
30 days.

## See also

- [Channels](../use/channels.md) is the person's page: how to add, share and remove one.
- [`channel answer`](../reference/commands-work.md#channel-answer) and the other commands of a channel.
