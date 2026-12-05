# Build and check a spot

You can build a whole spot from the terminal: start it, run it, look at it, check it, then hand it over. A coding agent
works the same way. Each step is one `openspot` command.

## Choose how to build it

Build each spot the simplest way that does what it must. Take the next way only when the one before it can't do it.

| Way | Take it when | It costs |
| --- | --- | --- |
| A shell script that prints [blocks](reference/blocks.md) | Always first. Blocks and [classes](reference/classes.md) draw lists, cards, sheets and forms. | Nothing more. |
| [JavaScript](further/javascript.md) | It must answer as people type, in the same keystroke. | It runs inside Openspot. |
| [A compiled program](further/swift.md), such as Swift or Rust | It needs a Mac API that no command reaches. | The language's tools, and a build after each edit. |
| [Your own view](further/views.md) | Classes can't draw it, such as a chart, a motion or a game. | A SwiftUI file, built before it first shows. |
| [`stay = true`](further/staying.md) | It must keep state in memory between calls, or start slowly. | A process that keeps running. |

When you take a way past the shell script, say why in your answer.

## Look up what you need

```text
openspot guide
```

It prints the map of the guide: the address and the size of each page, and of each section of a long one.
`openspot guide <address>` prints one page or page/section. `openspot guide <word>` prints the row of a key, a block,
a class or a command. `openspot guide --find <words>` lists each part that holds the words.

## Start from a spot that works

```text
openspot spot new "Weather" --from list
```

It writes `weather.spot` in your spots folder and prints the file to change. The spot's id is `weather`. Pick the kind,
`button`, `list`, `number` or `form`, closest to what your spot shows. Before you write much, read a spot that already
does something close, such as one that comes with Openspot.

## Run each call

```text
openspot spot run weather show
openspot spot run weather press openspot.item=kyiv
```

Each run calls your spot as the panel does, and prints what it printed. Try each word your spot answers. Give each
input as `<name>=<value>`, and an input that Openspot adds with `openspot.` before its name. A compiled spot needs
`spot build` after each edit; see [Build it while you develop](further/swift.md#build-it-while-you-develop).
`--dry-run` runs an action as a [dry-run](reference/spot-toml.md#dry-run):

```sh
openspot spot run weather clear-history --dry-run
```

## Look at it

```text
openspot render spot weather --card wide card.png
openspot render spot weather sheet.png
```

The first draws the card, the second the sheet. Open the images: a run can print the right lines and still look wrong.

## Show it in the Store

The Store shows your spot by its samples: frames it could print, with made-up data, each a file in `samples/`.
Openspot draws them and runs none of your code.

```text
weather.spot/
  weather.sh
  samples/
    1-sunny-morning.frame
    2-storm-warning.frame
```

Save 2 to 4 samples, each a moment that shows what your spot does, such as a warning or a quiet hour. The number orders
them, the words after it are the caption, and the first is the card the Store shows. A sample holds blocks:

```ini
item=kyiv
title=Kyiv
detail=Sunny, 21°
```

Start from what `spot run` prints, with made-up data in place of the person's own. Look at each sample as a sheet,
and as a card at each size your card draws:

```text
openspot render spot weather --sample 1-sunny-morning sample.png
openspot render spot weather --sample 1-sunny-morning --card wide sample.png
```

Once your spot is added, `openspot render store --spot weather --sample 1-sunny-morning --sheet store.png` draws its
Store page at that sample.

## When a call fails

```text
openspot spot log weather
```

It prints the last calls Openspot made to your spot, each with its stdin, stdout, stderr and exit code. The Timeline
keeps each failed call under `spot:weather tag:failure`, and the warning sign on the card opens it.

## Check it

```text
openspot check spots --json ~/.config/openspot/spots
```

It loads and runs each spot of the folder once. It prints `[]` when nothing is wrong, or a fault for each mistake,
such as an unknown key or a button whose action `[actions]` doesn't declare. Fix each one and check again until it
prints `[]`.

## Hand it over

```text
openspot spot open weather --select
```

It opens the panel with your spot selected, so the person sees it at once. Then tell them what the spot runs on their
Mac: each command it starts, each file it reads or writes, and each site it fetches.
