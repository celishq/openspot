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

The event gives these values:

- `id`: the alert's id.
- `button`: the button you pressed, if any.
- `status`: `answered`, `closed` or `timeout`.
- `fields`: each field of its form, one `name=value` per line.

## Get alerts from anywhere

A server, a CI job or any app can send you alerts through a channel. A channel needs an account; see
[Manage your account](account.md).

1. Open the Settings of Alerts, and click + under Channels.
2. Type a name, such as Deploys, and click Add.
3. Click Copy Command, or press `⌘` Return. The command holds the channel's token and shows only once.
4. Run the command where your program runs.

A channel takes the same inputs as `add`, one per line, such as `title=`, `approve=` and `timeout=`. Its name shows as
who sends each alert.

- Your Mac reads new alerts when you open the panel, and each minute while it's open. While an alert of a channel waits
  for your answer, it also reads every 15 minutes with the panel closed.
- A channel and its alerts show only on the Mac that made it. It stays yours when you replace your key.
- To hear a channel's alerts while the panel is closed, keep its Notify on.
- To remove a channel, select it and click −, or press `⌘⌫`. Its alerts leave, and its token stops working.
- The server can read an alert's words until its program reads your answer. End-to-end encryption comes later.
- Alerts arrive at `api.openspot.sh`. To use a server of your own, see [Choose the servers of Openspot](change-settings.md#choose-the-servers-of-openspot).

A program waits for a channel's answer in the same way:

- The server holds the request for up to 55 seconds. It answers `200` with your answer, such as `button=approve`.
- Still waiting, it answers `202` with `id=<id>` and `status=pending`.
- Then send the same request again, with that `id`, to wait on. An answer that came in between comes back at once.
- A closed alert answers `status=closed`, and one whose time ran out `status=timeout`. Sending the same
  request again doesn't move that time.
- With the header `Accept: application/json`, the answer is JSON, such as
  `{ "button": "approve", "status": "answered", "fields": { "note": "Ship it" } }`. A `202` is
  `{ "id": "<id>", "status": "pending" }`.

## Change or remove an alert you sent

An alert that no longer holds, such as a deploy that a newer build replaced, can change or leave. Give it an `id`:

```sh norun
curl -d 'title=Deploy build 412?
approve=Deploy
id=deploy' "$OPENSPOT_ALERTS"
```

- To change it, send another with the same `id`. It changes in place. It keeps the time it has left, unless you give a new `timeout`.
- To remove it, run `curl -X DELETE "$OPENSPOT_ALERTS/deploy"`. A program that waits for it gets `status=closed`.
- You answer only the words you saw. If an alert changed or left before your answer arrived, Openspot tells you that the
  answer wasn't sent, and shows the new words.
- An alert that you already answered can't be removed. The channel answers `409`, and the program still gets your answer.

## Ask before an agent runs a risky command

Have your coding agent run this before a command that deletes or deploys:

```sh norun
answer=$(openspot spot run alerts add from="Coding agent" title="Run rm -rf dist?" approve=Run reject=Skip)
[ "$answer" = "button=approve" ] && rm -rf dist
```

The agent waits until you answer. Skip, a close or no answer leaves `dist` as it is.

## Approve a deploy from CI

Keep the channel's address as a secret of your CI, such as `OPENSPOT_ALERTS`. Then ask before the deploy:

```sh norun
ask="title=Deploy build $BUILD to production?
approve=Deploy
reject=Cancel
id=deploy-$BUILD
timeout=30m"
answer=status=pending
while echo "$answer" | grep -q status=pending; do
  answer=$(curl -s -d "$ask" "$OPENSPOT_ALERTS")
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
[ "$used" -gt 90 ] && curl -s -d "title=The disk is $used% full" "$OPENSPOT_ALERTS"
```
