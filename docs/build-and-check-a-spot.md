# Build and check a spot

You, or a coding agent, can build a whole spot from the terminal. Each step, from start to hand-off, is one `openspot`
command.

## Choose how to build it

Take the simplest way that does what your spot needs. Move to the next only when the one before can't.

| Way | Take it when | It costs |
| --- | --- | --- |
| A shell script that prints [blocks](reference/blocks.md) | Always first. Blocks and [classes](reference/classes.md) draw lists, cards, sheets and forms. | Nothing. |
| [JavaScript](further/javascript.md) | It must answer as people type, in the same keystroke. | It runs inside Openspot. |
| [A compiled program](further/swift.md) | It needs a Mac API that no command reaches. | Its tools, and a build after each edit. |
| [Your own view](further/views.md) | Classes can't draw it, like a chart or a game. | A SwiftUI file, built before it shows. |
| [`stay = true`](further/staying.md) | It must keep state in memory between calls, or it starts slowly. | A process that keeps running. |

When you take a way past the shell script, say why in your answer.

## Look up what you need

```text
openspot guide
```

It prints the map of the guide, with the address and size of each part.

- `openspot guide <address>` prints one part.
- `openspot guide <word>` prints the row of a key, a block, a class or a command.
- `--find <words>` prints each part that holds the words.

## Start from a spot that works

```text
openspot spot new "Weather" --from list
```

It writes `weather.spot`, with the id `weather`, and prints the file to change. Pick the kind closest to what your spot
shows: `button`, `list`, `number` or `form`. Before you write much, read a spot that does something close, like one
that comes with Openspot.

## Run each call

```text
openspot spot run weather show
openspot spot run weather press openspot.item=kyiv
```

Each run calls your spot as the panel does, and prints what it printed. Try each word your spot answers.

Give each input as `<name>=<value>`. Put `openspot.` before an input that Openspot adds. `--dry-run` runs an action as
a [dry-run](reference/spot-toml.md#dry-run). A compiled spot needs `spot build` after each edit. See
[Build it while you develop](further/swift.md#build-it-while-you-develop).

## Look at it

```text
openspot render spot weather --card wide card.png
openspot render spot weather sheet.png
```

They draw the card and the sheet. Open them, since a run can print the right lines and still look wrong.

## Show it in the Store

The Store shows your spot by its samples. A sample is a frame your spot could print, with made-up data, in a file like
`samples/1-sunny-morning.frame`. Openspot draws samples and runs none of your code.

Save 2 to 4 samples, each a moment that shows what your spot does, like a warning or a quiet hour. The number orders
them, and the words after it are the caption. The Store shows the first as the card. A sample holds blocks:

```ini
item=kyiv
title=Kyiv
detail=Sunny, 21°
```

Start from what `spot run` prints, with made-up data. Look at each sample as a sheet, and as a card at each size:

```text
openspot render spot weather --sample 1-sunny-morning sample.png
openspot render spot weather --sample 1-sunny-morning --card wide sample.png
```

To draw the Store page of an added spot, run
`openspot render store --spot weather --sample 1-sunny-morning --sheet store.png`.

## When a call fails

```text
openspot spot log weather
```

It prints the last calls, each with its stdin, stdout, stderr and exit code. The Timeline keeps each failed call under
`spot:weather tag:failure`. Click the warning sign on the card to open it.

## Check it

```text
openspot check spots --json ~/.config/openspot/spots
```

It loads and runs each spot in the folder once, and prints a fault for each mistake, like an unknown key, a button
whose action `[actions]` doesn't declare, or an `openspot` call whose use `uses` doesn't list. Fix each one until it prints `[]`.

## Hand it over

```text
openspot spot open weather --select
```

It opens the panel with your spot selected. Then tell people what your spot runs on their Mac: each command it starts,
each file it reads or writes, and each site it fetches.
