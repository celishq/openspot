# How Openspot works

**Openspot is a runtime, and a spot is a building block that runs in it.**

A spot is a folder with `spot.toml` and a program. Openspot runs the program with a
word, such as [`show` or `press`](docs/reference/spot-toml.md#reserved-words), and the program prints what to show.
[The protocol](docs/reference/protocol.md) is that exchange, line by line.

<img src="docs/images/panel.png" alt="The Openspot panel: a search field, then a card for each spot" width="360">

Start with **[Your first spot](docs/first-spot.md)**: one folder, two files, five minutes. Then
[Build and check a spot](docs/build-and-check-a-spot.md) from the terminal: run it, look at it and check it.

## Two ways to talk

Openspot and a spot talk in two ways, and only two. An **action** is a call that waits for its answer: "do this, and
tell me the result". An **event** is news that waits for nothing: "this happened". Both go both ways.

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

An action has typed inputs and outputs. It may ask the person, with a form or a view. The caller gets the outputs as an
`out=` block, a failure, or exit 4 when the person closes it. An event's sender never learns who heard it.

## A spot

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

A spot calls or hears only a party it declared. Openspot's commands are the runtime's own actions, and a `use` binds a
spot to them. Another spot is reached through `[bindings]`, and hearing its events needs one too.

The program is one of two things. A `.js` file runs inside the app. Any other program runs as the Mac runs it: a script
with `#!`, or a binary. Openspot builds no language. A compiled spot names the command that makes its program in
[`build`](docs/reference/spot-toml.md#keys), and `main` names the program it makes. A share ships the built program, a
universal binary for Apple and Intel, so a Mac with no developer tools runs it. It ships the program's source too.

```text
  ports.spot/
    spot.toml        main = "ports"
                     build = "make"           (a Makefile beside it)
    ports.swift      the source, which build reads
    ports            the program, which build makes and Openspot runs
```

A reaction to an event may act: it may call actions and write its own data. It opens a sheet or a form only when a
person's act started its chain, such as an install or a press in another spot. A reaction to the Mac, a timer or a
schedule never opens one; it sends a notification instead.

## One press

The person presses Send on a card of Invoice. Invoice calls Mail and waits, then tells whoever listens. Ledger binds
Invoice as `invoice`, so it hears the news.

```text
  Openspot                   Invoice                    Mail                 Ledger
      | the person presses Send |                         |                     |
      | ======== send ========> |                         |                     |
      | <=== run mail.send ==== |                         |                     |
      |                         | waits                   |                     |
      | ===================== send =====================> |                     |
      | <================= out= id=42 =================== |                     |
      | ===== out= id=42 =====> |                         |                     |
      | <-- emit sent id=42 --- |                         |                     |
      |                         | goes on at once         |                     |
      | ------------------------- invoice.sent id=42 -------------------------> |
      | <==== its answer ====== |                         |                     |
      |                         |                         |                     | [on] reacts
```

## Places

A spot shows in places, and each place has one name. A class prefix of that name, such as `card:hidden`, applies a
class only there; see [Prefixes](docs/reference/classes.md#prefixes). The map shows each place on the Mac.

```text
  +------------------------------------------------------------------------------------------+
  | menu bar                                   menubar                                       |
  +------------------------------------------------------------------------------------------+
  |                                                                                          |
  |     +---------------------- the panel -----------------------+    +------------------+   |
  |     |  [ the field: what people type ] [chip]                |    | notification     |   |
  |     |                                     +- attachments     |    +------------------+   |
  |     |  search   rows that answer the field                   |                           |
  |     |                                                        |                           |
  |     |  +---------+ +---------+ +---------+                   |                           |
  |     |  | card    | | card    | | card    |                   |                           |
  |     |  +---------+ +---------+ +---------+                   |                           |
  |     +--------------------------------------------------------+                           |
  |                                                                                          |
  |     +------------------ sheet -------------------+ +--- peek ---+                        |
  |     |  the page a card or the field opens,       | | a quick    |                        |
  |     |  in the panel's place                      | | preview of |                        |
  |     |  > a row                                   | | what is    |                        |
  |     |                                            | | selected   |                        |
  |     +--------------------------------------------+ +------------+                        |
  +------------------------------------------------------------------------------------------+
```

| Place          | Is                                                  | Opens it                            | Prefix          | In `places` |
| -------------- | --------------------------------------------------- | ----------------------------------- | --------------- | ----------- |
| `card`         | The spot on the panel.                              | The panel's key.                    | `card:`         | yes, the default |
| `sheet`        | The page a card or the field opens.                 | A press on its card, or the field.  | `sheet:`        | no          |
| `search`       | Rows in the panel's search.                         | What people type in the field.      | none            | yes         |
| `menubar`      | The spot in the menu bar.                           | The person turns it on.             | `menubar:`      | yes         |
| `notification` | A notification.                                     | The `notify` command.               | `notification:` | no          |
| `peek`         | A quick preview of a selected row, card or chip.    | `⌘P` on what is selected.           | `peek:`         | no          |
| `attachments`  | What a chip in the field holds, under the field.    | Tab, which picks the chip.          | `attachments:`  | no          |

The [`places`](docs/reference/spot-toml.md#keys) key lists the places a person can turn on: `card`, `search` and
`menubar`. With no `places`, it is `["card"]`.

A window and a float are not places. Each shows a sheet, and the person picks how in the spot's Settings: in the panel,
in a window of its own, or in a small window at the pointer.

## The six primitives

| Primitive   | Is                                                          | Such as                              |
| ----------- | ----------------------------------------------------------- | ------------------------------------ |
| spot        | A folder with `spot.toml` and a program in any language.    | `ports.spot`                         |
| action      | A call that waits for its answer. Exactly one spot answers. | `press`, `[actions.send]`            |
| event       | News that waits for nothing. Many spots hear it, or none.   | `openspot.panel.open`, `invoice.sent` |
| frame       | What a spot shows: a tree of blocks.                        | `item=4120` with `title=:3000`       |
| parameter   | A named slot of a type.                                     | an input, an output, a setting       |
| reach       | Whom a spot may call or hear.                               | `[uses]`, `[bindings]`               |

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

## Versions

This is protocol `1`. A spot may say so with `protocol = 1` in `spot.toml`, and a spot without the key is protocol 1.

A minor version, such as 1.1, only adds. It may add a word Openspot calls, a command, a use, a kind of block, a class or
a key. A word never changes what it means, and a word that is cut is never used again. A change that breaks a spot
would be protocol 2.

Three rules let the protocol hold still:

1. Each word of Openspot with a dot starts with [`openspot.`](docs/reference/spot-toml.md#reserved-words), such as
   `openspot.sheet.more`, and each new kind of block has a dot, such as `chart.line`. The words of 1.0 without one, such
   as `show`, `press` and `search`, keep their names. A spot's own ids and views never have a dot.
2. Each name has one owner. A spot's own keys on a row live under `data.`: `data.path=` comes back as
   `input.openspot.item.data.path`. Each input that Openspot adds lives under `input.openspot.`. Openspot never names a key `data.*`,
   and a spot never names an input `openspot`.
3. A list repeats its key, once per value. A value holds no commas, tabs or `k=v` pairs.

Protocol 1.0 freezes only what the reference specifies: [the protocol](docs/reference/protocol.md) (the word in argv,
the lines on stdin, the process link and the exit codes), the [lines of a frame](docs/reference/protocol.md#lines), the
[nine kinds of block and their keys](docs/reference/blocks.md), the
[types](docs/reference/spot-toml.md#types), `spot.toml`, the [words Openspot calls](docs/reference/spot-toml.md#words-openspot-calls),
these three rules, and the [stay framing](docs/reference/protocol.md#stay-framing). The commands and the Swift API of a view
grow by adding and never change a word, but they are not frozen whole. The commands for tests, `panel press`,
`panel key` and `panel type`, are not part of the protocol and may change.

Some values are defaults, not protocol: the time limits, the pause in typing, each size limit and the size of a peek.
Each may change in any version.

An older Openspot meets words of a newer minor version, and a newer one meets mistakes. Each word it doesn't know is
handled so:

| Unknown word                          | `openspot check` | When Openspot loads or reads it                         |
| ------------------------------------- | ---------------- | ------------------------------------------------------- |
| A key in `spot.toml` or in a frame    | fails            | Skips it and logs it once, so a spot for 1.2 runs on 1.0. |
| A kind of block                       | fails            | Draws the block's title and detail.                     |
| A use                                 | fails            | Refuses the spot.                                       |
| A `protocol` of a newer major version | fails            | Refuses the spot, and says "Update Openspot".           |
