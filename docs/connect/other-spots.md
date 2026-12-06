# Talk to other spots

Spots talk in two ways. An action is a call that waits for its answer. An event is news that waits for nothing.
Here Focus calls an action of Reminders, then sends an event that Streak hears:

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

An action may ask people, with a form or a view. An event may lead to a sheet only when a person's act sent it.

A spot calls or hears only a spot it binds in `[bindings]`. People approve each binding when they add your spot.

## Call an action

Focus asks Reminders, a spot of the Openspot store, when to start the next session. Reminders draws the time picker.

`focus.spot/spot.toml`:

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

Choose Next session later in the `⌘K` menu, and pick Tomorrow in the tiles of Reminders. Tomorrow, a notification says Time
to focus.

`[bindings]` names another spot by its [`id`](../reference/spot-toml.md#keys), such as `reminders`, or `openspot/timeline`
for a spot of the app. The name, here `picker`, can't be one of the
[reserved words](../reference/spot-toml.md#reserved-words).

`openspot run picker.pick` runs `pick` and waits. `--out until` prints only that output, one value a line. Without it,
the command prints the whole `out=` block.

Exit 4 means people closed what it showed, which isn't a failure.
[How a command ends](../reference/commands.md#how-a-command-ends) lists each code. To see a spot's actions with their
inputs and outputs, run `openspot spot actions reminders`.

When `pick` answers with a view, it shows over your sheet. Until the run ends, each call of that view has your spot's id
in `input.openspot.for`. The view ends the call with `spot.send`, and the next run of `pick` answers `out=`.

In JavaScript, `env.picker.pick()` runs the same action, and `env.emit()` sends an event.

## Tell other spots what happened

`[events.finished]` declares Focus's event and the type of each value. `openspot emit` checks each value and exits 2
on a wrong one. A spot that listens binds Focus and names the event in `[on]` as `<binding>.<event>`:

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

Run Finish Focus, and a notification says Nice: 25 minutes of focus. Streak's run is a reaction. Because a press
started its chain, it may also open a sheet; see [What a reaction may do](../react/mac-events.md#what-a-reaction-may-do).

## Next

- [Attach what people work on](attachments.md)
- [spot.toml](../reference/spot-toml.md)
