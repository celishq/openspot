# Share your spot

Once your spot works, you can give it to others: as one signed file to a friend, in a folder that others import, or in the Store, where anyone can get it.

The examples on this page share Ports, the spot of [Your first spot](../first-spot.md).

## Write its page

The first thing a friend sees of Ports is its page, not its code. People read `readme.md` in the spot's folder in the
Store and before they add your spot. Ports could say:

```md
Lists the programs that listen on a port. Press a row to stop it.

![Ports in the panel](ports.png)
```

It's Markdown, and an image line shows an image or a video. [`readme.md`](../reference/spot-toml.md#readmemd) says what
the page shows, and [Show it in the Store](../build-and-check-a-spot.md#show-it-in-the-store) adds pictures beside it.

## Share it as a file

To share a spot, press `⌘K` on its card, then choose Share (`⌘⇧C`). You can also run:

```sh
openspot spot share ports
```

Openspot signs a release with your account and copies `Ports.spot` to the clipboard. The panel shows Ready to share,
with the file to drag into a message and your account's stamp. The first time, it asks for a handle and makes your key.

Your files go as they are, so check them for secrets first. That includes the source of the program and of each view.
[The folder](../reference/spot-toml.md#the-folder) says which files a share leaves out, and how big it can be.

A share of changed files adds the next version. [What a share writes](../reference/spot-file.md#what-a-share-writes)
says what Openspot keeps.

## Publish it to a folder

Use this to offer your spots to a team as a folder or a GitHub repository, not to one friend. To publish Ports into a
folder of spots, run:

```sh
openspot spot publish ports ~/Developer/spots
```

It signs as Share does, after Touch ID, and writes the signed folder, with `.openspot/`, over
`~/Developer/spots/ports.spot/`. Your friend imports its spots with the Import spot or
`openspot store open --file <folder>`.

If you push the folder to a public GitHub repository, such as `github.com/you/spots`, your friend can import its spots
with the Import spot or `openspot store open --file <link>`.

A folder or a GitHub repository isn't a store: Openspot reads it once and never checks it for an update, so your friend
imports it again to take a newer version. To offer updates, [publish to the Store](#publish-to-the-store).

A spot copied into the folder by hand doesn't install; see
[What a share writes](../reference/spot-file.md#what-a-share-writes).

## Publish to the Store

Use this to offer your spot to everyone who opens the Store tab. To publish Ports to the Store, run:

```sh norun
openspot spot publish ports --store
```

Or choose Publish to Store on the Ready to share page. Openspot signs as Share does, uploads the files the Store lacks,
and posts the release. It prints the release's event id.

The release is proposed until an admin of the Store approves or rejects it. Only an admin and you see it before then. An
admin lists the proposed releases, and approves one or rejects it with a reason by its event id:

```sh norun
openspot store proposed
openspot store approve <event>
openspot store reject <event> "It reads your clipboard without saying so."
```

Then the Store tab lists Ports, and Get installs it. Openspot tells you of the verdict within about 15 minutes, even
when the Hub is closed. To see each of your releases and its state, run `openspot store releases`. The Store keeps a copy of its list, so it shows while your Mac is
offline. To add a store of your own, type its relay and its Blossom server in Settings › Developer › Stores, and the
Store shows it in its own section. To replace the default store, add `default = true` to its `[[stores]]` table in
`config.toml`, or run Openspot with `OPENSPOT_RELAY` and `OPENSPOT_BLOSSOM`.

## Add a shared spot

On the other side, your friend has `Ports.spot` in a message. To add a shared spot, your friend double-clicks
`Ports.spot`, drops it on the panel, or pastes it with `⌘V`. The Store opens at its page. It shows your readme, the
trust lines, and your chop beside your name as its author. A click on your name shows Signed By, with your versions
and each other signer below.

The page is [the review](../../TRUST.md#the-review-before-an-add). Install adds the file as they saw it. A `.zip` of
the spot, as a messenger may send it, opens the same way; see [The layout](../reference/spot-file.md#the-layout).

`openspot spot add` takes the file, a folder, a git URL, or a link to one spot:

```sh
openspot spot add ~/Downloads/Ports.spot
openspot spot add https://github.com/owner/spots/tree/main/clock.spot
```

## Update and fork a spot

You'll keep changing Ports after your friend has it. Each share of a change is its next version, and when your friend
adds it, their Ports updates. An update that adds a use waits for their yes;
[Updates](../../TRUST.md#updates) says what else waits. People see the day of each version, never a hash.

- A spot you add is yours to change. When you share a spot that someone else signed, your release follows theirs and
  makes a fork.
- When the maker shares a release on top of yours, the people who have their spot take it as an update.

## See also

- [Signed releases](../../TRUST.md#signed-releases) says what Openspot checks in a shared spot.
- [Other spots and the Store](../reference/commands-spots.md) lists `spot share`, `spot add` and the other commands.
