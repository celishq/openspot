# Build and check a spot

You, or a coding agent, can build a whole spot from the terminal, with one `openspot` command for each step. Start from a
spot that works, then run it, look at it and check it after each change.

The examples on this page build Weather, a spot that shows the weather in your city.

## Choose how to build it

Take the simplest way that does what your spot needs. Move to the next only when the one before can't:

| Way | Take it when | It costs |
| --- | --- | --- |
| A shell script that prints [blocks](reference/blocks.md) | Always first. Blocks and [classes](reference/classes.md) draw lists, cards, sheets and forms. | Nothing. |
| [JavaScript](further/javascript.md) | It must answer as people type, in the same keystroke. | It runs inside Openspot. |
| [A compiled program](further/swift.md) | It needs a Mac API that no command reaches. | Its tools, and a build after each edit. |
| [Your own view](further/views.md) | Classes can't draw it, like a chart or a game. | A SwiftUI file, built before it shows. |
| [`stay = true`](further/staying.md) | It must keep state in memory between calls, or it starts slowly. | A process that keeps running. |

When you take a way past the shell script, say why in your answer.

To read these docs in the terminal, run `openspot guide` for their map, and `openspot guide <word>` for the row of a key,
a block, a class or a command.

## Start from a spot that works

To make a spot, run:

```sh
openspot spot new "Weather" --from list
```

It writes `weather.spot`, with the id `weather`, and prints the file to change. The kinds are `button`, `list`,
`number` and `form`, so pick the one closest to what your spot shows. Before you write much, read a spot that does
something close, like one that comes with Openspot.

## Run each call

After each change, run each word your spot answers, as the panel calls it:

```sh
openspot spot run weather show
openspot spot run weather press openspot.item=kyiv
```

Each run prints what your spot printed. [What each word gets](reference/protocol.md#what-each-word-gets) lists the
inputs you can give.

## Look at it

A run can print the right lines and still look wrong. To draw the card and the sheet, run:

```sh
openspot render spot weather --card wide card.png
openspot render spot weather sheet.png
```

Then open each picture.

## Find why a call fails

When a call fails, the card shows a warning sign. To see the last calls, each with its stdin, stdout, stderr and exit
code, run:

```sh
openspot spot log weather
```

To open the failed calls in the Timeline, click the warning sign, or press `⌘Y` on the card. To have a coding agent fix
one, press `⌘K` on the run and copy a prompt.

## Let Openspot check it

When Openspot runs, it checks and draws a spot of your spots folder after each change. To wait for that and see what it found, run:

```sh norun
openspot check spot weather
```

It prints each fault, or `No faults.`, and the path of each picture. In a sandbox, such as the one of Codex, `spot run` and `render`
can't start a spot, so use this and `spot log` there.

## Check it

A spot can look right and still hold a mistake, such as a use it forgot to declare. To load and run each spot of
a folder once, run:

```sh
openspot check spots --json ~/.config/openspot/spots
```

It prints a fault for each mistake, like an unknown key or a button whose action `[actions]` doesn't declare. Fix each one
until it prints `[]`.

When your spot has code worth testing, keep the tests in its `tests` folder, name the command that runs them in
[`test`](reference/spot-toml.md#tests), such as `test = "sh tests/run.sh"`, and run:

```sh
openspot spot test weather
```

## Hand it over

When your spot passes its check, open the panel with its card selected:

```sh
openspot spot open weather --select
```

Then tell people what your spot runs on their Mac: each command it starts, each file it reads or writes, and each site
it fetches.

## See also

- [The `openspot` command](reference/commands.md) lists every command and flag.
- [Share your spot](further/share.md) signs it for others, and shows it in the Store.
