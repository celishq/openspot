# Let your programs ask you

An alert is a question or a note from a program, such as a coding agent, a script or a server. It shows on the Alerts
card, first on your panel. [Answer an alert](the-panel.md#answer-an-alert) says how you answer it.

## Send an alert from this Mac

A program on this Mac sends an alert with `openspot spot run alerts add`:

```sh norun
openspot spot run alerts add title="Build passed" detail="412 tests in 6 minutes."
```

An alert with no button ends at once. It prints the alert's id, such as `id=k3x9`.

`add` takes these inputs:

| Input     | Is                                                                        |
| --------- | ------------------------------------------------------------------------- |
| `title`   | What it asks or tells. Always needed.                                     |
| `detail`  | A second, quieter line.                                                   |
| `icon`    | An SF Symbol, an emoji or a logo, beside the words.                       |
| `from`    | Who sends it, such as `CI`.                                               |
| `approve` | The words of the main button, which answers `button=approve`.             |
| `reject`  | The words of the other button, which answers `button=reject`. Needs `approve`. |
| `form`    | The [fields](../act/forms.md) to fill in. Needs `approve`.                |
| `view`    | The whole card, its buttons too, as blocks. Takes no `approve` or `reject`. |
| `id`      | Its id. A random one when you give none.                                  |
| `timeout` | How long it stays, such as `90s`, `10m` or `2h`. 24 hours at most.        |

- A `view` takes `text`, `number`, `picture`, `box` and `button` blocks and what changes their look. Its buttons only answer you, so an
  `action` or a `data` value in it does nothing. A picture from the web shows only in an alert of a channel.
- An alert with no button only tells. It stays until you dismiss it, or for 24 hours.
- An alert with a button asks. It stays until you answer, or for 1 hour. It also leaves when Openspot quits, since its
  `add` ends then, so ask again.
- An `add` with the id of an alert that waits changes that alert in place. When it asks, it waits for the answer too.
- `openspot spot run alerts remove id=<id>` takes an alert away, as closed.
- `openspot spot run alerts list` prints the id of each alert that waits.

## Ask and wait for your answer

A program can stop before a step it shouldn't take alone, and ask you. You stay in the loop:

1. The program adds an alert with buttons.
2. The alert shows on your panel.
3. You press a button, or `⌘` Return for the main one.
4. The program gets your answer and goes on.

An `add` with buttons waits for your answer, in one line:

```sh norun
openspot spot run alerts add title="Deploy build 412?" approve=Deploy reject=Cancel && deploy
```

It prints `button=approve` or `button=reject`, and each field of its form, such as `note=Ship it`. Its exit code says
how the alert ended:

- `0`: you pressed a button.
- `4`: you dismissed it, or a program removed it.
- `5`: its time ran out.

So `&& deploy` runs only after an answer. To deploy only on Deploy, check the button:

```sh norun
answer=$(openspot spot run alerts add title="Deploy build 412?" approve=Deploy reject=Cancel) || exit 1
[ "$answer" = "button=approve" ] && deploy
```

A program that lost its call runs the same `add` again with the same `id`, and waits again.

## Send an alert from a spot

A spot binds Alerts and runs its `add`; see [Talk to other spots](../connect/other-spots.md). To hear each answer, it
names the event `alerts.answered` in `[on]`. In its `spot.toml`:

```toml
[bindings]
alerts = { spot = "alerts" }

[on]
"alerts.answered" = true
```

A spot in JavaScript adds an alert with `env.alerts.add()`:

```js norun
await env.alerts.add({ title: "Build 412 passed", id: "build-412" })
```

An alert with buttons keeps `add` waiting. So a spot adds it without `await`, and hears the answer in its handler:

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

When Openspot starts again, the spot adds each ask that still matters, such as at `"openspot.panel.open"`. The same `id`
never shows twice.

The event tells only of alerts from this Mac, not of one from a channel. It gives these values:

- `id`: the alert's id.
- `button`: the button you pressed, if any.
- `status`: `answered`, `closed` or `timeout`.
- `fields`: each field of its form, one `name=value` per line.

## Get alerts from anywhere

A server, a CI job or any app can send you alerts through a [channel](channels.md):

1. Open the Settings of Alerts, and click Add a Channel. Or choose one of yours under Add.
2. Choose Settings › Channels, select it, and click Copy Command.
3. Run the command where your program runs.

Any text becomes an alert. Its first line is the title, and the rest is the detail:

```sh norun
curl -d 'Backup done' "$OPENSPOT_CHANNEL"
```

To ask, or to say more, send the inputs of `add`, one per line, such as `title=`, `approve=` and `timeout=`. Leave out
`from`, since the channel's name shows as who sends it. A JSON object with the same keys works too.

- An alert comes at once, also while the panel is closed. To see no notification then, turn off Notify in the Settings of
  Alerts.
- When your Mac is off, the alert waits on the server, locked so that only your Mac can read it.
- When your answer can't reach the server, Openspot sends it again later. If it comes too late, Openspot tells you.

To wait for the answer, add `?wait` and a time to the address:

- The server holds the request for up to 55 seconds. It answers `200` with your answer, such as `button=approve`.
- Still waiting, it answers `202` with `receipt=<receipt>` and `status=pending`. Then `GET` the address with
  `/<receipt>` after it, to wait on. An answer that came in between comes back at once.
- A closed alert answers `status=closed`, one whose time ran out `status=timeout`, and one that can't show `error=` and why.
- With the header `Accept: application/json`, the answer is JSON, such as `{ "button": "approve", "note": "Ship it" }`.

## Change or remove an alert you sent

Each message you send answers with its receipt, such as `receipt=k7x…`. Keep it to change or remove the alert:

```sh norun
curl -X PUT -d 'title=Deploy build 413?
approve=Deploy' "$OPENSPOT_CHANNEL/$receipt"
curl -X DELETE "$OPENSPOT_CHANNEL/$receipt"
```

- An alert changes in place, and a press on its old words counts for nothing. It keeps the time it has left, unless you give a new `timeout`.
- Without the receipt, give each alert an `id`. A new one with the same `id` takes the place of the one that waits. When both say the
  same, your answer goes to both senders. Otherwise the older one ends with `status=closed`.
- A program that waits for an alert you remove gets `status=closed`.
- An alert that you already answered can't change or leave. The channel answers `409`, and the program still gets your answer.

## Ask before an agent runs a risky command

Have your coding agent run this before a command that deletes or deploys:

```sh norun
answer=$(openspot spot run alerts add from="Coding agent" title="Run rm -rf dist?" approve=Run reject=Skip)
[ "$answer" = "button=approve" ] && rm -rf dist
```

The agent waits until you answer. Skip, a close or no answer leaves `dist` as it is.

## Approve a deploy from CI

Keep the channel's address as a secret of your CI, such as `OPENSPOT_CHANNEL`. Then ask before the deploy:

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

The job waits for you, then deploys or stops.

## Hear when a long job ends

Put an `add` after a long build or a cron job on your Mac. An alert with no buttons only tells:

```sh norun
make release; openspot spot run alerts add from=make title="Release build ended" detail="Exit code $?"
```

The alert stays until you dismiss it with `⌫`, or for 24 hours.

## Get a warning from your home server

Add a channel for the server, then send an alert from a check it runs every hour:

```sh norun
used=$(df --output=pcent / | tail -1 | tr -dc 0-9)
[ "$used" -gt 90 ] && curl -s -d "title=The disk is $used% full" "$OPENSPOT_CHANNEL"
```
