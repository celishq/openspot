# How Openspot works

**Openspot is a runtime, and a spot is a building block that runs in it.**

A spot is a folder with `spot.toml` and a program. Openspot runs the program with a word, such as `show` or `press`.
The program prints what to show.

<img src="docs/images/panel.png" alt="The Openspot panel: a search field, then a card for each spot" width="360">

Start with **[Your first spot](docs/first-spot.md)**: one folder, two files, five minutes. Then
[Build and check a spot](docs/build-and-check-a-spot.md) from the terminal. After that, pick what you want your spot to do.

## Show

- [A list you can press](docs/show/a-list.md)
- [A value on the card](docs/show/the-card.md)
- [Lay out a sheet](docs/show/a-layout.md)
- [Peek at a row](docs/show/peek.md)

## Act

- [Run an action by name](docs/act/actions.md)
- [Ask for details in a form](docs/act/forms.md)

## Remember

- [Settings people choose](docs/remember/settings.md)
- [Keep your own data](docs/remember/data.md)
- [Keep a copy that goes old](docs/remember/cache.md)
- [Keep a timeline](docs/remember/timeline.md)

## React

- [Run every minute or on a schedule](docs/react/on-a-schedule.md)
- [Answer when the Mac changes](docs/react/mac-events.md)
- [Answer as people type](docs/react/typing.md)

## Connect

- [Use the Mac: clipboard, screen, timers](docs/connect/the-mac.md)
- [Use another spot](docs/connect/other-spots.md)
- [Attach what people work on](docs/connect/attachments.md)
- [Fetch from the web](docs/connect/the-web.md)

## Go further

- [Keep your spot running](docs/further/staying.md)
- [Write it in JavaScript](docs/further/javascript.md)
- [Build a compiled spot](docs/further/swift.md)
- [Draw your own view](docs/further/views.md)
- [Share your spot](docs/further/share.md)

## Reference

- [spot.toml](docs/reference/spot-toml.md)
- [The protocol](docs/reference/protocol.md)
- [Blocks](docs/reference/blocks.md)
- [Classes](docs/reference/classes.md)
- [The openspot command](docs/reference/commands.md)
- [The .spot file](docs/reference/spot-file.md)

## The model

The rest of this page shows how the parts fit. You don't need it to write your first spot.

### Two ways to talk

Openspot and a spot talk in two ways, both ways round. An **action** is a call that waits for its answer: "do this,
and tell me the result". An **event** is news that waits for nothing: "this happened".

```text
        Openspot, the runtime                                 a spot
  +------------------------------+                 +------------------------------+
  |  a press, a key, a schedule  | ==== action ==> |  show, press, an action      |
  |                              | <=== answer === |  a frame, a form or an error |
  |                              |                 |                              |
  |  its commands, and the       | <=== action === |  openspot run, a command     |
  |  actions of other spots      | ==== answer ==> |  it waits for the outputs    |
  |                              |                 |                              |
  |  openspot.panel.open, and    | ---- event ---> |  [on] hears it               |
  |  the events of other spots   | <--- event ---- |  openspot emit               |
  +------------------------------+                 +------------------------------+

  ====>  an action: one spot answers it, and the caller waits
  ---->  an event: many spots hear it, or none, and the sender goes on at once
```

An action has typed inputs and outputs, and may ask the person with a form or a view. The caller gets an `out=` block,
a failure, or exit 4 when the person closes what it showed. An event's sender never learns who heard it.

### A spot

A spot is a program. It offers actions. It sends events. Its `spot.toml` says what it may reach.

```text
                          +----------------------------+
  actions it offers ----> |                            | ----> actions it calls
   show, press, ...       |                            |        Openspot's commands ([uses]),
   [actions.<id>]         |           a spot           |        other spots' ([bindings])
                          |                            |
  events it hears ------> |    spot.toml + a program   | ----> events it sends
   [on]                   |                            |        [events.<name>]
                          |                            |
  settings it reads ----> |                            | ----> what it answers
   [settings]             |                            |        a frame, a form, an error,
                          +----------------------------+        or out= with its outputs
```

A spot calls or hears only a party it declared. Openspot's commands are the runtime's own actions, and a use lets a
spot call them. Another spot is reached, and heard, through `[bindings]`.

The program is a `.js` file that runs inside the app, or any program the Mac runs; see
[The program](docs/reference/spot-toml.md#the-program).

A reaction to an event may act. It opens a sheet or a form only when a person's act started its chain; see
[Words Openspot calls](docs/reference/spot-toml.md#words-openspot-calls).

### Places

A spot shows in places. Each place has one name, which is also a class prefix: `card:hidden` applies only on the card.
[Prefixes](docs/reference/classes.md#prefixes) lists them.

| Place          | Is                                                  | Opens it                            | Prefix          |
| -------------- | --------------------------------------------------- | ----------------------------------- | --------------- |
| `card`         | The spot on the panel.                              | The panel's key.                    | `card:`         |
| `sheet`        | The page a card or the field opens.                 | A press on its card, or the field.  | `sheet:`        |
| `search`       | Rows in the panel's search.                         | What people type in the field.      | none            |
| `menubar`      | The spot in the menu bar.                           | The person turns it on.             | `menubar:`      |
| `notification` | A notification.                                     | The `notify` command.               | `notification:` |
| `peek`         | A quick preview of a selected row, card or chip.    | `⌘P` on what is selected.           | `peek:`         |
| `attachments`  | What a chip in the field holds, under the field.    | Tab, which picks the chip.          | `attachments:`  |

The [`places`](docs/reference/spot-toml.md#keys) key lists the places a person can turn on: `card`, `search` and
`menubar`, `["card"]` by default. A window and a float are not places: each shows a sheet, as the person picks in the
spot's Settings, in the panel, in a window of its own, or in a small window at the pointer.
