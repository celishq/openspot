# Talk to other spots

Your spot can call an action of another spot and use the answer, or tell other spots what happened and let them
react.

The examples on this page come from three spots. Focus asks Reminders when to start your next session, and when a
session ends, Streak counts your minutes. Each section shows only the lines it adds, and
[the whole spot](#the-whole-spot) of Focus is at the end.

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
of the relay store, draws a time picker. Focus binds it as `picker` in its `spot.toml`:

```toml
[bindings]
picker = { spot = "reminders" }
```

Its `later` action runs `pick` through that name, and adds a timer at the time people picked:

```sh part
later)
  picked=$(openspot run picker.pick title="Next session" --out until)
  case $? in 0) ;; 4) exit 0 ;; *) exit 1 ;; esac
  openspot timer add "$picked" start
  ;;
```

To try it, open Focus, press Next session later, and pick Tomorrow in the tiles of Reminders. Tomorrow, a
notification says Time to focus.

`[bindings]` names another spot by its [`id`](../reference/spot-toml.md#id), such as `reminders`.
[`[bindings]`](../reference/spot-toml.md#bindings) says which names a binding may take.

`openspot run picker.pick` runs `pick` and waits. `--out until` prints only that output;
[run](../reference/commands-spots.md#run) says what it prints without it.

Exit code 4 means people closed what the action showed, which isn't a failure;
[How a command ends](../reference/commands.md#how-a-command-ends) lists each code. To see a spot's actions with their
inputs and outputs, run:

```sh
openspot spot actions reminders
```

When `pick` answers with a view, it shows over your sheet; [The answer](../reference/protocol.md#the-answer) says how
the view ends the call.

In JavaScript, `env.picker.pick()` runs the same action.

## Add an action to every card

To put an action of your spot in the `⌘K` menu of other spots' cards, give it `offers = ["actions"]`:

```toml
[actions.star]
title = "Star"
offers = ["actions"]
```

It shows under your spot's name, and a press calls `star` with the card's spot id as `input.openspot.item=`. The menu
lists your first three actions while it has room, and typing finds the rest.

To choose which cards get it, add words after `actions`, with commas between them, such as `["actions mine, on-panel"]`:

| Word                     | The action shows                                            |
| ------------------------ | ----------------------------------------------------------- |
| `mine`, `core`, `builtin` | On people's own spots, the ones that come with Openspot, or the app's own. |
| `on-panel`, `off-panel`  | Only on a spot that is on the panel, or off it.             |
| `running`                | Only while the spot has a program running in the background. |
| `search`                 | Only when people type in the menu.                          |

An action named `<id>.<name>`, such as `[actions."star.week"]`, shows in the submenu of `star`.

People can take your spot's actions out of these menus with its [Context Menu switch](../use/the-panel.md#choose-where-a-spot-shows).

## Pipe through another spot

An action can work on bytes, such as a picture, and pass them on, like a command in a shell pipeline. Optimize, an example
in `examples/optimize.spot`, makes a picture smaller. Its `optimize` action takes the picture as a `pipe` input and gives it
back as a `pipe` output:

```toml
[actions.optimize]
title = "Optimize"
offers = ["attachments"]
takes = ["image"]
inputs.picture = { type = "pipe", required = true }
outputs.picture = { type = "pipe" }
```

Your program's own stdin and stdout carry its calls, so it reads the `pipe` input with `openspot pipe in` and sends
the `pipe` output with `openspot pipe out`. Optimize does it in Swift, in `examples/optimize.spot/main.swift`. A shell spot that
shrinks a PNG with `pngquant` does it in one line:

```sh norun
#!/bin/sh
case "$1" in
  optimize) openspot pipe in | pngquant - | openspot pipe out ;;
esac
```

Tiny Shot, an example in `examples/tiny-shot.spot`, binds Optimize as `optimizer` and puts it in the middle of a
pipeline. Its one line takes a picture of an area, shrinks it and copies it, with no file:

```sh norun
openspot screen shot area - | openspot run optimizer.optimize | openspot clipboard copy
```

`openspot run` hands its stdin to the `pipe` input, and prints the `pipe` output on its stdout; see
[run](../reference/commands-spots.md#run). Each byte passes unchanged. When the reader quits early, the chain ends.

## Tell other spots what happened

Use an event when other spots may want to react, and your spot shouldn't wait for them, as Focus doesn't wait for
whoever counts its minutes. `[events.finished]` declares Focus's event and the type of each value:

```toml
[events.finished]
minutes = { type = "number", required = true }
```

Its `finish` action sends the event:

```sh part
finish) openspot emit finished minutes=25 ;;
```

`openspot emit` checks each value; see [How a command ends](../reference/commands.md#how-a-command-ends). In
JavaScript, `env.emit()` sends an event.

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

`streak.sh` reads the event's values with `value`, from the [shell helper](../reference/protocol.md#the-shell-helper):

```sh
#!/bin/sh
. "$OPENSPOT_SH"
case "$1" in
  focus.finished) openspot notify "Nice: $(value minutes) minutes of focus" ;;
esac
```

When you press Finish Focus, a notification says Nice: 25 minutes of focus. Streak's run is a reaction. A press started
its chain, so it may also open a sheet; see [What a reaction may do](../react/mac-events.md#what-a-reaction-may-do).

## The whole spot

<details>
<summary>Focus</summary>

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

</details>

## See also

- [Attach what people work on](attachments.md) hands what people work on to a spot.
- [`[bindings]`](../reference/spot-toml.md#bindings) and [`[events.<name>]`](../reference/spot-toml.md#eventsname) list
  every key.
