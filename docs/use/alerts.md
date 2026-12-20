# Let your programs ask you

An alert is a question or a note from a program, such as a coding agent, a script or a server. It shows on the Alerts
card, first on your panel. [Answer an alert](the-panel.md#answer-an-alert) says how you answer it.

## Ask and wait for your answer

A program can stop before a step it shouldn't take alone, and ask you. You stay in the loop:

1. The program sends an alert with buttons, and waits.
2. The alert shows on your panel.
3. You press a button, or Return for the main one.
4. The program gets your answer and goes on.

On this Mac, `openspot alert` with `--approve` waits, then prints the button you pressed:

```sh norun
openspot alert --title "Delete the build folder?" --approve Delete --reject Keep
```

```text
button=approve
```

Its exit code says how the alert ended:

- `0`: you answered. It prints `button=approve` or `button=reject`.
- `4`: you closed the alert.
- `5`: its time ran out, 1 hour by default.

[`openspot alert`](../reference/commands-show.md#alert) lists every flag, such as `--form` for fields to fill in.

From another computer, a [sender](#get-alerts-from-anywhere) waits in the same way:

- The server holds the request for up to 60 seconds. It answers `200` with your answer, such as `button=approve`.
- Still waiting, it answers `202` with `id=<id>`.
- Then read the answer at the same address, with `/<id>` after it. It answers `202` again until you answer.
- A closed alert answers `status=closed`, and one whose time ran out `status=timeout`.

## Get alerts from anywhere

A server, a CI job or any app can send you alerts through a sender. A sender needs an account; see
[Manage your account](account.md).

1. Open the Settings of Alerts, and click + under Senders.
2. Type a name, such as CI, and click Add.
3. Click Copy Command, or press `⌘` Return. The command holds the sender's token and shows only once.
4. Run the command where your program runs.

The sender takes the same words as the flags of `openspot alert`, one per line, such as `title=`, `approve=` and
`timeout=`.

- Your Mac reads new alerts when you open the panel, and every minute.
- An answer goes back to the sender, and the alert leaves each of your Macs.
- With a sender's Notify switch on, its alerts show a notification while the panel is closed.
- To stop a sender, select it and click −, or press `⌘⌫`. Its token stops working.
- [`openspot alert sender`](../reference/commands-show.md#alert-sender-add) does the same from Terminal.

## Ask before an agent runs a risky command

Have your coding agent run this before a command that deletes or deploys:

```sh norun
answer=$(openspot alert --from "Coding agent" --title "Run rm -rf dist?" --approve Run --reject Skip)
[ "$answer" = "button=approve" ] && rm -rf dist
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

Put `openspot alert` after a long build or a cron job on your Mac. An alert with no buttons only tells, and the command
ends at once:

```sh norun
make release; openspot alert --from make --title "Release build ended" --detail "Exit code $?"
```

The alert stays until you dismiss it with `⌫`, or for 24 hours.

## Get a warning from your home server

Add a sender for the server, then send an alert from a check it runs every hour:

```sh norun
used=$(df --output=pcent / | tail -1 | tr -dc 0-9)
[ "$used" -gt 90 ] && curl -s -d "title=The disk is $used% full" "$OPENSPOT_ALERTS"
```

Turn on the sender's Notify switch to see the warning while the panel is closed.
