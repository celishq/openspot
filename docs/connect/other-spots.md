# Talk to other spots

Your spot can call an action of another spot and use the answer, or tell other spots what happened and let them react.
It reaches only the spots it binds in `[bindings]`, and people approve each binding when they add your spot.

Focus asks Reminders when to start your next session, and when a session ends, Streak counts your minutes.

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

[events.finished]
minutes = { type = "number", required = true }
```

`focus.spot/focus.sh`:

```sh
#!/bin/sh
case "$1" in
  show) printf 'item=later\ntitle=Next session later\naction=later\n\nitem=finish\ntitle=Finish Focus\naction=finish\n' ;;
  later)
    picked=$(openspot run picker.pick title="Next session" --out until)
    case $? in 0) ;; 4) exit 0 ;; *) exit 1 ;; esac
    openspot timer add "$picked" start
    ;;
  start) openspot notify "Time to focus" ;;
  finish) openspot emit finished minutes=25 ;;
esac
```

## Call an action

Use an action of another spot when it already does what you need, such as asking people for a time. `[bindings]` gives the
spot a name, here `picker`, by its [`id`](../reference/spot-toml.md#id).

`openspot run picker.pick` runs `pick` and waits. Reminders answers with a view, which shows over your sheet until people
pick a time. `--out until` prints only that output. Exit code 4 means people closed what the action showed, which isn't a
failure. [run](../reference/commands-spots.md#run) lists each argument.

When your spot and the other one together read people's data and send it, Openspot asks people the first time. Until they
allow it, `run` exits with code 2 and events between the two don't arrive.

To see a spot's actions with their inputs and outputs, run:

```sh
openspot spot actions reminders
```

In JavaScript, `env.picker.pick()` runs the same action.

## Tell other spots what happened

Use an event when other spots may want to react, and yours shouldn't wait for them. `[events.finished]` declares the event
and its values, and `openspot emit` sends it. In JavaScript, `env.emit()` does.

A spot that listens binds Focus, and names the event in `[on]` as `<binding>.<event>`.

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
. "$OPENSPOT_SH"
case "$1" in
  focus.finished) openspot notify "Nice: $(value minutes) minutes of focus" ;;
esac
```

When you press Finish Focus, a notification says Nice: 25 minutes of focus. Your press started the chain, so Streak may
also open a sheet; see [What a reaction may do](../reference/protocol.md#what-a-reaction-may-do).

## Pipe through another spot

An action can work on bytes, such as a picture, and pass them on, like a command in a shell pipeline. It takes a `pipe`
input and gives a `pipe` output:

```toml
[actions.optimize]
title = "Optimize"
offers = ["attachments"]
takes = ["image"]
inputs.picture = { type = "pipe", required = true }
outputs.picture = { type = "pipe" }
```

Your program's own stdin and stdout carry its calls, so it reads the input with `openspot pipe in` and sends the output with
`openspot pipe out`:

```sh norun
#!/bin/sh
case "$1" in
  optimize) openspot pipe in | pngquant - | openspot pipe out ;;
esac
```

Tiny Shot, in `examples/tiny-shot.spot`, binds this spot as `optimizer`, takes a picture of an area, shrinks it and copies
it, with no file:

```sh norun
openspot screen shot area - | openspot run optimizer.optimize | openspot clipboard copy
```

## See also

- [Two ways to talk](../../SPOTS.md#two-ways-to-talk) shows actions and events side by side.
- [Attach what people work on](attachments.md) hands what people work on to a spot.
- [`[bindings]`](../reference/spot-toml.md#bindings) and [`[events.<name>]`](../reference/spot-toml.md#eventsname) list
  every key.
