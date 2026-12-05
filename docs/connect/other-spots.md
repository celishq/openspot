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

An action may ask the person, with a form or a view. An event may lead to a sheet only when a person's act sent it.

A spot calls or hears only a spot it binds in `[bindings]`. People approve each binding when they add your spot.

## Call an action

Focus asks Snooze, a spot of the Openspot store, when to start the next session. Snooze draws the time picker.

`focus.spot/spot.toml`:

```toml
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

Choose Next session later in the `⌘K` menu. The tiles of Snooze show over your sheet. Pick Tomorrow, and tomorrow a
notification says Time to focus.

`[bindings]` gives another spot a name in your spot, here `picker`. The name is none of the
[reserved words](../reference/spot-toml.md#reserved-words). A spot's id is the [`id`](../reference/spot-toml.md#keys)
of its `spot.toml`, or the name of its folder, such as `snooze`. The spots of the app have ids such as
`openspot/timeline`. Openspot's own commands are its actions too, and your spot reaches them through `[uses]`.

`openspot run picker.pick` runs the action `pick` of Snooze and waits. `--out until` prints only the output `until`,
one value a line, such as `2026-11-24T09:00:00+01:00`. Without it, the command prints the whole `out=` block.

The `case $?` line reads how the run ended. Exit 4 means people closed what it showed. That's not a failure, so end
with `exit 0`. [How a command ends](../reference/commands.md#how-a-command-ends) lists each code.

`openspot spot actions snooze` prints a spot's actions with their inputs and outputs.

An action that answers with a view, as `pick` does, shows it over your sheet. Until the run ends, each call of that
view, such as a press, its typed text or one of its pages, has `input.openspot.for` with your spot's id. The view ends
the call with `spot.send`, and the run of `pick` that follows answers `out=`.

In JavaScript, `env.picker.pick()` runs the same action, and `env.emit()` sends an event.

## Tell other spots what happened

Focus declares its event in `[events.finished]`, with the type of each value. `finish` sends it with
`openspot emit finished minutes=25`. `openspot emit` checks each value, and exits 2 on a wrong one.

A spot that listens binds Focus and names the event in `[on]` as `<binding>.<event>`:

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

```sh
#!/bin/sh
case "$1" in
  focus.finished) openspot notify "Nice: $(sed -n 's/^input.minutes=//p') minutes of focus" ;;
esac
```

Run Finish Focus from the panel, and a notification says Nice: 25 minutes of focus. Openspot runs
`streak.sh focus.finished` with `input.minutes=25`. The run is a reaction, so it may act. A press started its chain, so
it may also open a sheet; see [What a reaction may do](../react/mac-events.md#what-a-reaction-may-do).

## Next

- [Attach what people work on](attachments.md)
- [spot.toml](../reference/spot-toml.md)
