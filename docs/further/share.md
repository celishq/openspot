# Share your spot

Once your spot works, you can give it to others: as one signed file to a friend, in a folder that a team imports, or in
the Store, where anyone can get it.

Your files go as they are, with the source of the program and of each view, so check them for secrets first.

## Write its page

People read `readme.md` in the spot's folder before they add your spot. Ports could say:

```md
Lists the programs that listen on a port. Press an item to stop it.

![Ports in the panel](ports.png)
```

[`readme.md`](../reference/spot-toml.md#readmemd) says what the page can show.

## Show it in the Store

The Store draws your spot from its samples. A sample is a frame your spot could print, with made-up data, in a file such as
`samples/1-sunny-morning.frame`. Save 2 to 4 moments that show what your spot does, starting from what `spot run` prints:

```ini
item=kyiv
title=Kyiv
detail=Sunny, 21°
```

To look at a sample as a sheet, on its card and on its Store page, run:

```sh
openspot render spot weather --sample 1-sunny-morning sheet.png
openspot render spot weather --sample 1-sunny-morning --card wide card.png
openspot render store --sample 1-sunny-morning weather store.png
```

[`samples/`](../reference/spot-toml.md#samples) says how the Store orders them.

## Share it as a file

To share a spot, choose Share in the `⌘K` menu of its card, or run:

```sh
openspot spot share ports
```

Openspot signs a release with your account and copies `Ports.spot` to the clipboard. Each share of a change adds the next
version. [What a share writes](../reference/spot-file.md#what-a-share-writes) says what the file holds, and
[Know who made a spot](../use/review.md#know-who-made-a-spot) what your friend sees.

## Publish it to a folder

To offer spots to a team, publish each one into a folder, which you can push to a public GitHub repository:

```sh
openspot spot publish ports ~/Developer/spots
```

Your team [imports](../use/store.md#import-spots-from-a-folder-or-github) the folder or the repository. Openspot reads it
once and never checks it for an update.

## Publish to the Store

To offer your spot to everyone, with updates, run:

```sh norun
openspot spot publish ports --store
```

The release is proposed until an admin approves it. `openspot store releases` shows the state of each of yours. To take
the spot out, run `openspot store remove ports`. Copies already installed stay, and a new version lists it again once an
admin approves it.

## Let someone else publish it

To let someone publish the next versions of your spot, add them as an author, then publish it once yourself:

```sh norun
openspot author add ports @alice --yes
openspot spot publish ports --store
```

Their versions update your spot, under your name, and each shows who signed it. Only you can add or remove an author.

## See also

- [Share a spot you made](../use/publish.md) does the same with no Terminal.
- [Who owns the spot](../reference/spot-file.md#who-owns-the-spot) says what makes a fork.
- [Other spots and the Store](../reference/commands-spots.md) lists every command, an admin's too.
