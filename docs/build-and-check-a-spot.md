# Build and check a spot

You, or a coding agent, can build a whole spot from the terminal, one `openspot` command for each step.

The steps follow the life of a spot. You choose how to build it, start from a spot that works, and run each call. Then
you look at what it draws, check it, and hand it over. [The `openspot` commands](../app/Help/commands.md#commands)
lists every command and flag.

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

## Look up what you need

Use the guide when you need a key, a block or a page of these docs in the terminal. To see its map, run:

```text
openspot guide
```

The map lists each part with its address and size. `openspot guide <address>` prints one part, and
`openspot guide <word>` prints the row of a key, a block, a class or a command. To find each part that holds some
words, add `--find <words>`.

## Start from a spot that works

Start each new spot from a kind that works. To make one, run:

```text
openspot spot new "Weather" --from list
```

It writes `weather.spot`, with the id `weather`, and prints the file to change. The kinds are `button`, `list`,
`number` and `form`, so pick the one closest to what your spot shows. Before you write much, read a spot that does
something close, like one that comes with Openspot.

## Run each call

Run each word your spot answers, as the panel calls it:

```text
openspot spot run weather show
openspot spot run weather press openspot.item=kyiv
```

Each run prints what your spot printed. Give each input as `<name>=<value>`, and put `openspot.` before an input that
Openspot adds. To run an action as a [dry-run](reference/spot-toml.md#dry-run), add `--dry-run`. A compiled spot needs
`openspot spot build` after each edit; see [Build a compiled spot](further/swift.md).

## Look at it

A run can print the right lines and still look wrong. To draw the card and the sheet, run:

```text
openspot render spot weather --card wide card.png
openspot render spot weather sheet.png
```

Then open each picture.

## Show it in the Store

The Store shows your spot by its samples. A sample is a frame your spot could print, with made-up data, in a file such
as `samples/1-sunny-morning.frame`. Openspot draws samples and runs none of your code.

Save 2 to 4 samples, each a moment that shows what your spot does, like a warning or a quiet hour. The number orders
them, and the words after it are the caption. The Store shows the first as the card. Start from what `spot run`
prints, with made-up data:

```ini
item=kyiv
title=Kyiv
detail=Sunny, 21°
```

To look at a sample as a sheet, and as a card at each size, run:

```text
openspot render spot weather --sample 1-sunny-morning sample.png
openspot render spot weather --sample 1-sunny-morning --card wide sample.png
```

To draw the Store page of an added spot, run
`openspot render store --spot weather --sample 1-sunny-morning --sheet store.png`.

## Find why a call fails

When a call fails, its card shows a warning sign. To see the last calls, each with its stdin, stdout, stderr and exit
code, run:

```text
openspot spot log weather
```

The Timeline keeps each failed call under `spot:weather tag:failure`. To open it, click the warning sign on the card.

## Check it

Check each spot before you hand it over. To load and run each spot of a folder once, run:

```text
openspot check spots --json ~/.config/openspot/spots
```

It prints a fault for each mistake, like an unknown key, a button whose action `[actions]` doesn't declare, or an
`openspot` call whose use `uses` doesn't list. Fix each one until it prints `[]`.

## Hand it over

When your spot works, open the panel with its card selected:

```text
openspot spot open weather --select
```

Then tell people what your spot runs on their Mac: each command it starts, each file it reads or writes, and each site
it fetches.

## See also

- [Your first spot](first-spot.md) builds a whole spot by hand.
- [The `openspot` commands](../app/Help/commands.md#commands) lists every command and flag.
- [Share your spot](further/share.md) sends it to a friend as one file.
