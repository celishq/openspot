# Build and check a spot

You can build a whole spot from the terminal, without the panel: start it, run it, look at it, check it, then hand it
over. A coding agent works the same way. Each step is one `openspot` command.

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

It prints the map of the guide: the address and the size of each page, and of each section of a long one. Print one
part by its address, a page or a page/section, and the row of a key, a block, a class or a command with
`openspot guide <word>`. `openspot guide --find <words>` lists each part that holds the words.

## Start from a spot that works

```text
openspot spot new "Weather" --from list
```

It writes a spot folder in your spots folder, such as `weather.spot`, and prints the file to change. Its ID is the
path of the folder with no extension, here `weather`. The kind is `button`, `list`, `number` or `form`: pick the one
closest to what your spot shows, then change it. Before you write much, read a spot that already does something close.
The spots that come with Openspot are a good place to look.

## Run each call

```text
openspot spot run weather show
openspot spot run weather press openspot.item=kyiv
```

Each run calls your spot as the panel does, and prints what it printed. A compiled spot needs `spot build` after each
edit first; see [Build it while you develop](further/swift.md#build-it-while-you-develop). Try each word your spot answers, with the
inputs the panel would give it. A spot with `[actions]` or `[on]` takes the name of a handler, then each input as
`<name>=<value>`. An input that Openspot adds takes `openspot.` before its name, such as `openspot.item=kyiv`.

An action with `dry-run = true` can run as a read, which prints what it would do and changes nothing:

```text
openspot spot run weather clear-history --dry-run
```

## Look at it

```text
openspot render spot weather --card wide card.png
openspot render spot weather sheet.png
```

The first draws the card, the second the sheet. Open the pictures: a run can print the right lines and still look wrong.

## Show it in the Store

The Store shows your spot by its samples: frames that it could print, with made-up data, each in a file of the
`samples` folder beside its script. Openspot draws them and runs none of your code, so people see your spot before they
add it.

```text
weather.spot/
  weather.sh
  samples/
    1-sunny-morning.frame
    2-storm-warning.frame
```

Save 2 to 4 samples, each a moment that shows what your spot does, such as a full day, a warning and a quiet hour. The
number orders them, and the words after it are the caption under each. The first is the card that the Store shows. A
sample holds the blocks that your spot prints:

```ini
item=kyiv
title=Kyiv
detail=Sunny, 21°
```

Start from what `openspot spot run weather show` prints, then put made-up data in place of the person's own. Look at
each sample as a sheet, and as a card at each size that your card draws:

```text
openspot render spot weather --sample 1-sunny-morning sample.png
openspot render spot weather --sample 1-sunny-morning --card wide sample.png
```

Each draws the sample with your spot's views, as the Store does, and runs none of its code. Once your spot is added,
`openspot render store --spot weather --sample 1-sunny-morning --sheet store.png` draws its page in the Store, at that
sample and as its sheet.

## When a call fails

```text
openspot spot log weather
```

It prints the last calls that Openspot made to your spot, each with its stdin, its stdout, its stderr and its exit code.
The Timeline keeps each call that failed, under `spot:weather tag:failure`, and the warning sign on the card opens it.

## Check it

```text
openspot check spots --json ~/.config/openspot/spots
```

It loads and runs each spot of the folder once. It prints `[]` when it finds nothing wrong, or a fault for each mistake,
such as a key that Openspot doesn't know, or a button whose action `[actions]` doesn't declare. Fix each one, and check again until it prints `[]`.

## Hand it over

```text
openspot spot open weather --select
```

It opens the panel with your spot selected, so the person sees it at once. Then tell them what the spot runs on their
Mac: each command it starts, each file it reads or writes, and each site it fetches.
