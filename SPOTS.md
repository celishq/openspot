# How Openspot works

A spot is a program that Openspot runs. It's a folder with `spot.toml` and a program in any language.

When people open the panel or press a card, Openspot runs the program with a word, such as `show` or `press`. The
program prints a few lines of text, and Openspot draws them as native cards, lists and buttons.

<img src="docs/images/panel.png" alt="The Openspot panel: a search field, then a card for each spot" width="360">

To start, build [your first spot](docs/first-spot.md). It takes one folder and two files. Then
[build and check it](docs/build-and-check-a-spot.md) from the terminal, and pick what you want your spot to do below. The [glossary](GLOSSARY.md) gives each word its one meaning.

## Show

- [Show a list](docs/show/a-list.md): items people search and press, such as your newest downloads.
- [Show a value on the card](docs/show/the-card.md): a line or a block right on the panel, without a press.
- [Lay out a sheet](docs/show/a-layout.md): blocks in rows and columns, with a list beside them.
- [Peek at an item](docs/show/peek.md): a quick preview of the selected item.

## Act

- [Run an action by name](docs/act/actions.md): a named act that people, agents and other spots can run.
- [Ask for details in a form](docs/act/forms.md): the values an action needs before it runs.

## Remember

- [Settings people choose](docs/remember/settings.md): values and secrets people set once.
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
- [Fetch from the web](docs/connect/the-web.md): read a page or an API.

## Go further

- [Keep your spot running](docs/further/staying.md): one process that keeps its values in memory.
- [Write it in JavaScript](docs/further/javascript.md): a spot that runs inside Openspot.
- [Build a compiled spot](docs/further/swift.md): a program in Swift or Rust, built from its source.
- [Draw your own view](docs/further/views.md): a block drawn in SwiftUI.
- [Share your spot](docs/further/share.md): a signed file, or a store.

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

A spot is a folder with `spot.toml` and a program. `spot.toml` says what the program offers and what it may reach.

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
| `sheet`        | What a card or the field opens.                     | Pressing its card, or the field.    | `sheet:`        |
| `search`       | Items in the panel's search.                        | What people type in the field.      | none            |
| `menubar`      | The spot in the menu bar.                           | People turn it on.                  | `menubar:`      |
| `notification` | A notification.                                     | The `notify` command.               | `notification:` |
| `peek`         | A quick preview of a selected item, card or attachment. | `⌘P` on the selection.              | `peek:`         |
| `attachments`  | What an attachment holds, under the field.          | Tab, which picks the attachment.    | `attachments:`  |

The [`places`](docs/reference/spot-toml.md#keys) key lists the places people can turn on: `card`, `search` and
`menubar`. It's `["card"]` by default. A window and a float aren't places. In a spot's Settings, people choose where its
sheet shows: in the panel, in a window of its own, or in a float, a small window at the pointer.
