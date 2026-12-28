# How Openspot works

**Openspot is a runtime, and a spot is a program that runs in it.**

A spot is a folder with `spot.toml` and a program. Openspot runs the program with an argument, like `show` or `press`,
and the program prints what to show.

<img src="docs/images/panel.png" alt="The Openspot panel: a search field, then a card for each spot" width="360">

## Start

- [Your first spot](docs/first-spot.md): Ports, a list of the programs that listen on a port.
- [Build and check a spot](docs/build-and-check-a-spot.md): run, look at and check your spot from the terminal.

## Show

- [Show a list](docs/show/a-list.md): items people search and press, such as your newest downloads.
- [Show a value at a glance](docs/show/the-card.md): a line or a block on the card or in the menu bar, without a press.
- [Lay out a sheet](docs/show/a-layout.md): blocks in rows and columns, with a list beside them.
- [Peek at an item](docs/show/peek.md): a quick preview of the selected item.
- [Show people how to start](docs/show/how-to-start.md): a guide in an empty sheet, and a first run after an install.

## Act

- [Run an action by name](docs/act/actions.md): a named act that people, agents and other spots can run.
- [Ask for details in a form](docs/act/forms.md): the values an action needs before it runs.
- [Let people add actions](docs/act/add-actions.md): actions that people make, each with its own shortcut.

## Remember

- [Settings people choose](docs/remember/settings.md): values and secrets people set once.
- [Keep a list in Settings](docs/remember/a-list-in-settings.md): a list your spot makes, with + and − under it.
- [Keep your own data](docs/remember/data.md): files your spot keeps between runs.
- [Keep a copy that goes old](docs/remember/cache.md): a value you fetched, until it's too old.
- [Keep a timeline](docs/remember/timeline.md): entries people can search later.

## React

- [Run every minute or on a schedule](docs/react/on-a-schedule.md): a card that stays fresh, or a run at set times.
- [Answer when the Mac changes](docs/react/mac-events.md): power, disks, devices, Calendar and more.
- [Answer as people type](docs/react/typing.md): results in the search, and slash commands.

## Connect

- [Use the Mac: clipboard, screen, timers](docs/connect/the-mac.md): the Mac's features through the `openspot` command.
- [Talk to other spots](docs/connect/other-spots.md): call their actions, and hear their events.
- [Attach what people work on](docs/connect/attachments.md): a link, words or files handed to your spot.
- [Put what people work on in the field](docs/connect/a-source.md): a source spot that gives the front tab, a file or a copy.
- [Fetch from the web](docs/connect/the-web.md): read a page or an API, from the sites you name.
- [Take text from anywhere](docs/connect/channels.md): a private address whose messages come to your spot.
- [Send an alert](docs/connect/send-alerts.md): a question or a note on the panel, from an agent, a script or a server.

## Go further

- [Keep your spot running](docs/further/staying.md): one process that keeps its values in memory.
- [Write it in JavaScript](docs/further/javascript.md): a spot that runs inside Openspot.
- [Write your own server](docs/further/server.md): a program of yours that answers each word.
- [Build a compiled spot](docs/further/swift.md): a program in Swift or Rust, built from its source.
- [Draw your own view](docs/further/views.md): a block drawn in SwiftUI.
- [Share your spot](docs/further/share.md): a signed file, or a store.

## Run a server

- [Run a spot server for your team](docs/server/start.md): from an empty folder to a first spot.
- [Say who can run what](docs/server/people-and-roles.md): people, and a role for each part of the work.
- [Write a spot for your team](docs/server/write-a-spot.md): a key that nobody sees, and a spot that knows who presses.
- [Ask for approval](docs/server/approvals.md): a second person agrees before an action runs.

## Reference

- [spot.toml](docs/reference/spot-toml.md)
- [The protocol](docs/reference/protocol.md)
- [JavaScript](docs/reference/javascript-api.md)
- [Blocks](docs/reference/blocks.md)
- [Classes](docs/reference/classes.md)
- [Logos](docs/reference/logos.md)
- [The openspot command](docs/reference/commands.md)
  - [What your spot shows](docs/reference/commands-show.md)
  - [What your spot keeps](docs/reference/commands-keep.md)
  - [What people work on](docs/reference/commands-work.md)
  - [Other spots and the Store](docs/reference/commands-spots.md)
  - [The Mac](docs/reference/commands-mac.md)
  - [The panel and the app](docs/reference/commands-panel.md)
  - [Build and check](docs/reference/commands-build.md)
  - [Calendar and Reminders](docs/reference/calendar-and-reminders.md)
  - [Screen capture](docs/reference/screen-capture.md)
  - [Spot stats](docs/reference/spot-stats.md)
- [The .spot file](docs/reference/spot-file.md)
- [The sandbox](docs/reference/sandbox.md)
- [config.toml](docs/reference/config.md)
- [server.toml](docs/reference/server-toml.md)
- [The keys of a theme](docs/reference/theme-keys.md)

## The model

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

[Run an action by name](docs/act/actions.md) and [Talk to other spots](docs/connect/other-spots.md) show both.

### A spot

A spot's `spot.toml` says what its program offers and what it may reach.

```text
  spot.toml ──names──▶ program ──prints──▶ frame ──holds──▶ blocks
     │                    ▲                                  item, box, text, number,
     │                    │ Openspot runs it with a word,    picture, button, field,
     │                    │ such as show, press or an action option, or a view
     │
     ├── [actions.<id>]   the actions it offers
     ├── [events.<name>]  the events it sends      [on]  the events it hears
     ├── [uses]           the commands of Openspot it may call
     ├── [bindings]       the other spots it may call or hear
     └── [settings]       the values people choose for it
```

[spot.toml](docs/reference/spot-toml.md) gives every key, and [The protocol](docs/reference/protocol.md) every
word and line.

### Places

A spot shows in places. [`places`](docs/reference/spot-toml.md#keys) says which ones people can turn on, and
[Prefixes](docs/reference/classes.md#prefixes) style a block for one place.

| Place          | Is                                                      | Opens it                         |
| -------------- | ------------------------------------------------------- | -------------------------------- |
| `card`         | The spot on the panel, or on the desktop.               | The panel's key.                 |
| `sheet`        | What a card or the field opens.                         | Pressing its card, or the field. |
| `search`       | Items in the panel's search.                            | What people type in the field.   |
| `menubar`      | The spot in the menu bar.                               | People turn it on.               |
| `notification` | A notification.                                         | The `notify` command.            |
| `peek`         | A quick preview of a selected item, card or attachment. | `⌘P` on the selection.           |
| `attachments`  | What an attachment holds, under the field.              | Tab, which picks the attachment. |
