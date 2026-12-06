# How Openspot works

**Openspot is a runtime, and a spot is a program that runs in it.**

A spot is a folder with `spot.toml` and a program. Openspot runs the program with a word, like `show` or `press`, and
the program prints what to show.

<img src="docs/images/panel.png" alt="The Openspot panel: a search field, then a card for each spot" width="360">

Start with **[Your first spot](docs/first-spot.md)**. It takes one folder, two files and five minutes. Then
[build and check a spot](docs/build-and-check-a-spot.md) from the terminal, and pick what you want your spot to do.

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

This section shows how the parts fit. You don't need it for your first spot.

### Two ways to talk

Openspot and a spot talk in two ways, in both directions. An **action** is a call that waits for its answer: "Do
this, and tell me the result." An **event** is news that waits for nothing: "This happened."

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

An action has typed inputs and outputs, and may ask people with a form or a view. The caller gets an `out=` block,
a failure, or exit 4 if people close what it showed. An event's sender never learns who heard it.

### A spot

A spot is a program that offers actions and sends events. Its `spot.toml` says what it may reach.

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

A spot calls or hears only a party it declared. Openspot's commands are its own actions, and a use lets a spot call
one. A spot reaches and hears another spot through `[bindings]`.

The program is a `.js` file that runs inside the app, or any program your Mac runs. See
[The program](docs/reference/spot-toml.md#the-program).

A spot may act when it hears an event. But it opens a sheet or a form only when a person's act started the chain. See
[Words Openspot calls](docs/reference/spot-toml.md#words-openspot-calls).

### Places

A spot shows in places. Each place's name is also a class prefix. For example, `card:hidden` applies only on the card.
[Prefixes](docs/reference/classes.md#prefixes) lists them.

| Place          | Is                                                  | Opens it                            | Prefix          |
| -------------- | --------------------------------------------------- | ----------------------------------- | --------------- |
| `card`         | The spot on the panel.                              | The panel's key.                    | `card:`         |
| `sheet`        | The page a card or the field opens.                 | Pressing its card, or the field.    | `sheet:`        |
| `search`       | Rows in the panel's search.                         | What people type in the field.      | none            |
| `menubar`      | The spot in the menu bar.                           | People turn it on.                  | `menubar:`      |
| `notification` | A notification.                                     | The `notify` command.               | `notification:` |
| `peek`         | A quick preview of a selected row, card or chip.    | `⌘P` on the selection.              | `peek:`         |
| `attachments`  | What a chip in the field holds, under the field.    | Tab, which picks the chip.          | `attachments:`  |

The [`places`](docs/reference/spot-toml.md#keys) key lists the places people can turn on: `card`, `search` and
`menubar`. It's `["card"]` by default. A window and a float aren't places. In a spot's Settings, people choose where its
sheet shows: in the panel, in a window of its own, or in a float, a small window at the pointer.
