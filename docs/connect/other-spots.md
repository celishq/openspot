# Talk to other spots

Your spot doesn't have to do everything itself. It can call an action of another spot and use the answer, or tell other
spots what happened and let them react.

The examples on this page come from three spots. Focus asks Reminders when to start your next session, and when a
session ends, Streak counts your minutes.

Spots talk in [two ways](../../SPOTS.md#two-ways-to-talk): an action waits for its answer, and an event waits for
nothing. An action may ask people, with a form or a view. Either way, your spot reaches only the spots it binds in
`[bindings]`, and people approve each binding when they add your spot. Here Focus calls an action of Reminders, then
sends an event that Streak hears:

```text
  Openspot                            Focus                    Reminders                 Streak
      | <------ run picker.pick ------- |                         |                         |
      |                                 | (waits)                 |                         |
      | ------------------------- pick -------------------------> |                         |
      |                                 |                         | shows its tiles,        |
      |                                 |                         | people pick one         |
      | <--------------------- out= until= ---------------------- |                         |
      | --------- out= until= --------> |                         |                         |
      | <- emit finished minutes=25 --- |                         |                         |
      |                                 | (goes on at once)       |                         |
      | --------------------------------- focus.finished ---------------------------------> |
      |                                 |                         |                         | runs it
```

## Call an action

Use an action of another spot when it already does what you need, such as asking people for a time. Reminders, a spot
of the Openspot store, draws the time picker. Focus binds it as `picker` in `focus.spot/spot.toml`:

```toml
main = "focus.sh"
title = "Focus"
icon = "timer"

[uses]
timer = "Reminds you when your next session starts."

[bindings]
picker = { spot = "reminders" }

[actions.later]
[actions.start]

[actions.finish]
title = "Finish Focus"

[events.finished]
minutes = { type = "number", required = true }
```

`focus.sh` runs `pick` through that name, and adds a timer at the time people picked:

```sh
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

To try it, choose Next session later in the `⌘K` menu, and pick Tomorrow in the tiles of Reminders. Tomorrow, a
notification says Time to focus.

`[bindings]` names another spot by its [`id`](../reference/spot-toml.md#id), such as `reminders`.
[`[bindings]`](../reference/spot-toml.md#bindings) says which names a binding may take.

`openspot run picker.pick` runs `pick` and waits. `--out until` prints only that output;
[run](../reference/commands-spots.md#run) says what it prints without it.

Exit code 4 means people closed what the action showed, which isn't a failure.
[How a command ends](../reference/commands.md#how-a-command-ends) lists each code. To see a spot's actions with their
inputs and outputs, run:

```sh
openspot spot actions reminders
```

When `pick` answers with a view, the view shows over your sheet; see [run](../reference/commands-spots.md#run).
[The answer](../reference/protocol.md#the-answer) says how the view ends the call.

In JavaScript, `env.picker.pick()` runs the same action.

## Tell other spots what happened

Focus doesn't need to know who counts its minutes, or wait while they do. Use an event when other spots may want to
react, and your spot shouldn't wait for them. `[events.finished]` declares Focus's event and the type of each value,
which `openspot emit` checks; see [How a command ends](../reference/commands.md#how-a-command-ends). In JavaScript,
`env.emit()` sends an event.

A spot that listens binds Focus, and names the event in `[on]` as `<binding>.<event>`. Streak listens in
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

`streak.sh` reads the event's values on stdin:

```sh
#!/bin/sh
case "$1" in
  focus.finished) openspot notify "Nice: $(sed -n 's/^input.minutes=//p') minutes of focus" ;;
esac
```

When you run Finish Focus, a notification says Nice: 25 minutes of focus. Streak's run is a reaction. A press started
its chain, so it may also open a sheet; see [What a reaction may do](../react/mac-events.md#what-a-reaction-may-do).

## See also

- [Attach what people work on](attachments.md) hands what people work on to a spot.
- [`[bindings]`](../reference/spot-toml.md#bindings) and [`[events.<name>]`](../reference/spot-toml.md#eventsname) list
  every key.
