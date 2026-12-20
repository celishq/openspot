# Let your programs ask you

An alert is a question or a note from a program, such as a coding agent, a script or a server. It shows on the Alerts
card, first on your panel. [Answer an alert](the-panel.md#answer-an-alert) says how you answer it.

## Send an alert from this Mac

A program on this Mac sends an alert with `openspot spot run alerts send`:

```sh norun
openspot spot run alerts send title="Build passed" detail="412 tests in 6 minutes."
```

It ends at once and prints the alert's id, such as `id=k3x9`.

`send` takes these inputs:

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
- An alert with a button asks. It stays until you answer, or for 1 hour.
- A `send` with the id of an alert that waits changes that alert in place.
- `openspot spot run alerts close id=<id>` takes an alert away, as closed.
- `openspot spot run alerts list` prints the id of each alert that waits.

## Ask and wait for your answer

A program can stop before a step it shouldn't take alone, and ask you. You stay in the loop:

1. The program sends an alert with buttons.
2. The alert shows on your panel.
3. You press a button, or Return for the main one.
4. The program reads your answer and goes on.

The program reads the answer with `openspot spot run alerts answer id=<id>`. Its exit code says whether you answered:

- `0`: the alert ended. It prints `button=approve` or `button=reject`, and each field of its form.
- `1`: it still waits.

A program waits with a loop:

```sh norun
id=$(openspot spot run alerts send title="Delete the build folder?" approve=Delete reject=Keep | sed -n 's/^id=//p')
until answer=$(openspot spot run alerts answer id="$id" 2>/dev/null); do sleep 2; done
echo "$answer" | grep -qx button=approve && rm -rf build
```

An alert that ended with no button prints its status:

- `status=closed`: you dismissed it, or a program closed it.
- `status=timeout`: its time ran out.

An id that Alerts doesn't know prints `status=closed`, so a loop always ends.

## Send an alert from a spot

A spot binds Alerts and runs its `send`; see [Talk to other spots](../connect/other-spots.md). In its `spot.toml`:

```toml
[bindings]
alerts = { spot = "alerts" }
```

A spot in JavaScript then sends one with `env.alerts.send()`, which gives back the alert's id:

```js norun
const { id } = await env.alerts.send({ title: "Ship build 412?", approve: "Ship", reject: "Wait" })
```

A script sends one with `openspot run alerts.send title="Ship build 412?" approve=Ship`.

## Get alerts from anywhere

A server, a CI job or any app can send you alerts through a sender. A sender needs an account; see
[Manage your account](account.md).

1. Open the Settings of Alerts, and click + under Senders.
2. Type a name, such as CI, and click Add.
3. Click Copy Command, or press `⌘` Return. The command holds the sender's token and shows only once.
4. Run the command where your program runs.

The sender takes the same inputs as `send`, one per line, such as `title=`, `approve=` and `timeout=`.

- Your Mac reads new alerts when you open the panel, and each minute while it's open.
- An answer goes back to the sender, and the alert leaves each of your Macs.
- To stop a sender, select it and click −, or press `⌘⌫`. Its token stops working.

A sender waits for your answer in the same way:

- The server holds the request for up to 60 seconds. It answers `200` with your answer, such as `button=approve`.
- Still waiting, it answers `202` with `id=<id>`.
- Then read the answer at the same address, with `/<id>` after it. It answers `202` again until you answer.
- A closed alert answers `status=closed`, and one whose time ran out `status=timeout`.

## Ask before an agent runs a risky command

Have your coding agent run this before a command that deletes or deploys:

```sh norun
id=$(openspot spot run alerts send from="Coding agent" title="Run rm -rf dist?" approve=Run reject=Skip | sed -n 's/^id=//p')
until answer=$(openspot spot run alerts answer id="$id" 2>/dev/null); do sleep 2; done
echo "$answer" | grep -qx button=approve && rm -rf dist
```

The agent waits until you answer. Skip, a close or no answer leaves `dist` as it is.

## Approve a deploy from CI

Keep the sender's address as a secret of your CI, such as `OPENSPOT_ALERTS`. Then ask before the deploy:

```sh norun
answer=$(curl -s -d "title=Deploy build $BUILD to production?
approve=Deploy
reject=Cancel
id=deploy-$BUILD
timeout=30m" "$OPENSPOT_ALERTS")
while [ "$answer" = "id=deploy-$BUILD" ]; do
  answer=$(curl -s "$OPENSPOT_ALERTS/deploy-$BUILD")
done
[ "$answer" = "button=approve" ] || exit 1
```

The job waits for you, then deploys or stops.

## Hear when a long job ends

Put a `send` after a long build or a cron job on your Mac. An alert with no buttons only tells:

```sh norun
make release; openspot spot run alerts send from=make title="Release build ended" detail="Exit code $?"
```

The alert stays until you dismiss it with `⌫`, or for 24 hours.

## Get a warning from your home server

Add a sender for the server, then send an alert from a check it runs every hour:

```sh norun
used=$(df --output=pcent / | tail -1 | tr -dc 0-9)
[ "$used" -gt 90 ] && curl -s -d "title=The disk is $used% full" "$OPENSPOT_ALERTS"
```
