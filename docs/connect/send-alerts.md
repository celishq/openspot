# Send an alert

An alert asks people something, or tells them something, on the Alerts card of the panel. An agent, a script, a server or
another spot can send one. [Answer an alert](../use/alerts.md) shows it from the side of people.

## Tell something

To say that a long job ended, run the `add` action of Alerts after it:

```sh norun
make release; openspot spot run alerts add from=make title="Release build ended" detail="Exit code $?"
```

An alert with no button stays until people dismiss it, or for 24 hours. The command ends at once and prints the alert's id,
such as `id=k3x9`.

## Ask, and wait for the answer

An alert with a button keeps the command waiting for the answer. So a coding agent can ask before a command that deletes or
deploys:

```sh norun
answer=$(openspot spot run alerts add from="Coding agent" title="Run rm -rf dist?" approve=Run reject=Skip)
[ "$answer" = "button=approve" ] && rm -rf dist
```

It prints `button=approve` or `button=reject`, then each field of its form, such as `note=Ship it`. The exit code says how the
alert ended:

| Code | Means                                             |
| ---- | ------------------------------------------------- |
| `0`  | People pressed a button, whichever it was.        |
| `4`  | They dismissed it, or a program removed it.       |
| `5`  | Its time ran out.                                 |

So check the button, not only the code. The alert leaves when Openspot quits. A program that lost its call runs the same `add`
again with the same `id`, and waits again.

## Choose what it says

| Input     | Is                                                                             |
| --------- | ------------------------------------------------------------------------------ |
| `title`   | What it asks or tells. Always needed.                                          |
| `detail`  | A second, quieter line.                                                        |
| `icon`    | An SF Symbol, an emoji or a logo, beside the words.                            |
| `from`    | Who sends it, such as `CI`.                                                    |
| `approve` | The words of the main button, which answers `button=approve`.                  |
| `reject`  | The words of the other button, which answers `button=reject`. Needs `approve`. |
| `form`    | The [fields](../act/forms.md) to fill in. Needs `approve`.                     |
| `view`    | The whole card, its buttons too, as blocks. Takes no `approve` or `reject`.    |
| `id`      | Its id. A random one when you give none.                                       |
| `timeout` | How long it stays, such as `90s`, `10m` or `2h`. 24 hours at most, and 1 hour for an ask without one. |

- An `add` with the id of an alert that waits changes that alert in place.
- A `view` takes `text`, `number`, `picture`, `box` and `button` blocks. Its buttons only answer, so an `action` or a `data` value
  in it does nothing. A picture from the web shows only in an alert of a channel.
- The card is two rows tall. A `view` of more than three blocks shows on the sheet, and the card shows its `title` with Answer….
- `openspot spot run alerts remove id=<id>` takes an alert away, and `openspot spot run alerts list` prints the id of each one that
  waits.

## Send one from your spot

Bind Alerts, and name its event to hear each answer. In `spot.toml`:

```toml
[bindings]
alerts = { spot = "alerts" }

[on]
"alerts.answered" = true
```

An alert with buttons keeps `add` waiting, so add it without `await`, and hear the answer in the handler:

```js norun
export default {
  async ship(input, env) {
    env.alerts.add({ title: "Ship build 412?", approve: "Ship", reject: "Wait", id: "ship-412" })
  },
  async "alerts.answered"({ id, button, status, fields }, env) {
    if (id === "ship-412" && button === "approve") await env.notify("Shipping build 412.")
  },
}
```

The event gives the `id`, the `button` people pressed, the `status` (`answered`, `closed` or `timeout`), and the `fields` of the
form, one `name=value` per line. It doesn't tell of an alert from a channel.

When Openspot starts again, add each ask that still matters, such as at `"openspot.panel.open"`. The same `id` never shows twice.

## Send one from another machine

People [add a channel](../use/send-to-your-mac.md#add-a-channel) in the Settings of Alerts, and keep its address as a secret, such
as `OPENSPOT_CHANNEL`. Any text sent there becomes an alert, with its first line as the title:

```sh norun
curl -d 'Backup done' "$OPENSPOT_CHANNEL"
```

To say more, send the inputs of `add`, one per line, or as a JSON object. Leave out `from`, since the channel's name shows as who
sends it.

To ask, add `?wait` and a time to the address. This CI job stops unless people press Deploy:

```sh norun
ask="title=Deploy build $BUILD to production?
approve=Deploy
reject=Cancel"
answer=$(curl -s -d "$ask" "$OPENSPOT_CHANNEL?wait=30m")
while echo "$answer" | grep -q status=pending; do
  receipt=$(echo "$answer" | sed -n 's/^receipt=//p')
  answer=$(curl -s "$OPENSPOT_CHANNEL/$receipt")
done
[ "$answer" = "button=approve" ] || exit 1
```

- The server holds each request for up to 55 seconds. It answers `200` with the answer, or `202` with `receipt=<receipt>` and
  `status=pending`. A `GET` of the address with `/<receipt>` after it waits on.
- An alert that closed answers `status=closed`, one whose time ran out `status=timeout`, and one that can't show `error=` and why.
- With the header `Accept: application/json`, the answer is JSON, such as `{ "button": "approve", "note": "Ship it" }`.

## Change or remove one you sent

Each message to a channel answers with its receipt, such as `receipt=k7x…`:

```sh norun
curl -X PUT -d 'title=Deploy build 413?
approve=Deploy' "$OPENSPOT_CHANNEL/$receipt"
curl -X DELETE "$OPENSPOT_CHANNEL/$receipt"
```

- A press on the old words counts for nothing. The alert keeps the time it has left, unless you give a new `timeout`.
- Without the receipt, give each alert an `id`. A new one with the same `id` takes the place of the one that waits. When both say
  the same, the answer goes to both senders. Otherwise the older one ends with `status=closed`.
- An alert that has its answer can't change or leave. The channel answers `409`, and the program still gets the answer.

## See also

- [Take text from anywhere](channels.md) brings the messages of a channel to a spot of yours.
- [Talk to other spots](other-spots.md) explains bindings and events.
