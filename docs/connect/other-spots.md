# Talk to other spots

Spots talk in two ways. An action is a call that waits for its answer. An event is news that waits for nothing.
Here Focus calls an action of Snooze, then sends an event that Streak hears:

```text
  Openspot                            Focus                    Snooze                    Streak
      | <------ run picker.pick ------- |                         |                         |
      |                                 | (waits)                 |                         |
      | ------------------------- pick -------------------------> |                         |
      |                                 |                         | shows its tiles,        |
      |                                 |                         | the person picks one    |
      | <--------------------- out= until= ---------------------- |                         |
      | --------- out= until= --------> |                         |                         |
      | <- emit finished minutes=25 --- |                         |                         |
      |                                 | (goes on at once)       |                         |
      | --------------------------------- focus.finished ---------------------------------> |
      |                                 |                         |                         | runs it
```

|                    | Action                                        | Event                                    |
| ------------------ | --------------------------------------------- | ---------------------------------------- |
| Says               | Do this, and tell me the result.              | This happened.                           |
| The sender         | waits for outputs, a failure or exit 4.       | goes on at once, and never learns who heard. |
| Who answers        | Exactly one spot.                             | Many spots, or none.                     |
| May ask the person | Yes, with a form or a view.                   | Only when a person's act sent it.        |
| Sent with          | `openspot run <binding>.<action>`             | `openspot emit <event> [name=value...]`  |
| Declared in        | `[actions.<id>]` of the spot that answers     | `[events.<name>]` of the spot that sends |

A spot calls or hears only a spot it binds in `[bindings]`. People approve each binding when they add your spot.

## Call an action

Focus asks Snooze when to start its next session, then reminds you at that time. It doesn't draw its own time
picker. Snooze, a spot of the Openspot store, draws it.

`focus.spot/spot.toml`:

```text
main = "focus.sh"
title = "Focus"
icon = "timer"

[uses]
timer = "Reminds you when your next session starts."

[bindings]
picker = { spot = "snooze" }

[actions.later]
[actions.start]

[actions.finish]
title = "Finish Focus"

[events.finished]
minutes = { type = "number", required = true }
```

`focus.spot/focus.sh`:

```text
#!/bin/sh
case "$1" in
  show) printf 'button=later\ntitle=Next session later\nscope=spot\n' ;;
  later)
    picked=$(openspot run picker.pick title="Next session" --out until)
    case $? in 0) ;; 4) exit 0 ;; *) exit 1 ;; esac
    openspot timer add "$picked" start
    ;;
  start) openspot notify "Time to focus" ;;
  finish) openspot emit finished minutes=25 ;;
esac
```

Choose Next session later in the `⌘K` menu. The tiles of Snooze show over your sheet. Pick Tomorrow, and tomorrow a
notification says Time to focus.

`[bindings]` gives another spot a name in your spot, here `picker`. The name can't be one of the
[reserved words](../reference/spot-toml.md#reserved-words), such as `openspot`, the start of Openspot's own words. A spot's id is the [`id`](../reference/spot-toml.md#keys) of its `spot.toml`, or the name of its folder without one, such as
`snooze`, and the spots of the app have ids such as `openspot/timeline`. Openspot's own commands, such as
`openspot timer add`, are its actions too, and your spot reaches them through `[uses]`.

`openspot run picker.pick` runs the action `pick` of Snooze and waits. Its tiles show over your sheet. When people
pick one, it prints the time:

```text
2026-11-24T09:00:00+01:00
```

`--out until` prints only the output `until`, one value a line. Without it, the command prints the `out=` block of the
answer, with a line for each output.

The `case $?` line reads how the run ended:

| Code | Means                                                        |
| ---- | ------------------------------------------------------------ |
| `0`  | Done. The values are on stdout.                              |
| `1`  | The other spot failed.                                       |
| `2`  | No such binding, action or input, or a value of the wrong type. |
| `4`  | People closed what it showed. That's not a failure, so end with `exit 0`. |

To see what you can run, print a spot's actions with their inputs and outputs:

```text
openspot spot actions snooze
```

An action that answers with a view, as `pick` does, shows it over your sheet. Until the run ends, each call of that
view, such as a press, its typed text or one of its pages, has `input.openspot.for` with your spot's id. So Snooze tells a time
for Focus from a press on its own card. The press ends the call with `spot.send`, and the run of `pick` that
follows answers `out=`.

In JavaScript, `env.picker.pick()` runs the same action, and `env.emit()` sends an event.

## Tell other spots what happened

Focus declares its event in `[events.finished]`, with the type of each value. Its `finish` action sends it with
`openspot emit finished minutes=25`. `openspot emit` checks each value against `[events.finished]`, and exits 2 on a
wrong one.

A spot that listens binds Focus and names the event in `[on]` as `<binding>.<event>`, as it names an event of Openspot, such as
`openspot.panel.open`.

`streak.spot/spot.toml`:

```toml
main = "streak.sh"
title = "Streak"
icon = "flame"

[bindings]
focus = { spot = "focus" }

[on]
"focus.finished" = true
```

`streak.spot/streak.sh`:

```text
#!/bin/sh
case "$1" in
  focus.finished) openspot notify "Nice: $(sed -n 's/^input.minutes=//p') minutes of focus" ;;
esac
```

Type `finish` in the panel, and press Return on Finish Focus. A notification says Nice: 25 minutes of focus.

Openspot runs `streak.sh focus.finished` with `input.minutes=25`, since Focus declares `minutes`.
[Words Openspot calls](../reference/spot-toml.md#words-openspot-calls) says when such an event comes. The run is a
reaction: it may act. A press on Finish Focus started its chain, so it may also open a sheet, as
[What a reaction may do](../react/mac-events.md#what-a-reaction-may-do) says.

## Next

- [Attach what people work on](attachments.md)
- [Use the Mac: clipboard, screen, timers](the-mac.md)
- [spot.toml](../reference/spot-toml.md)
