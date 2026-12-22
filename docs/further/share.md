# Share your spot

Once your spot works, you can give it to others: as one signed file to a friend, in a folder that others import, or in the Store, where anyone can get it.

The examples on this page share Ports, the spot of [Your first spot](../first-spot.md).

## Write its page

People read `readme.md` in the spot's folder in the Store and before they add your spot. Ports could say:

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

Openspot reads such a folder or repository once and never checks it for an update, so to offer updates,
[publish to the Store](#publish-to-the-store).

A spot copied into the folder by hand doesn't install; see
[What a share writes](../reference/spot-file.md#what-a-share-writes).

## Publish to the Store

Use this to offer your spot to everyone who opens the Store tab. To publish Ports to the Store, run:

```sh norun
openspot spot publish ports --store
```

Or choose Publish to Store on the Ready to share page. Openspot signs as Share does, uploads the files the Store lacks,
and posts the release. It prints the release's event id.

The release is proposed, and only an admin and you see it, until an admin approves or rejects it by its event id:

```sh norun
openspot store proposed
openspot store approve <event>
openspot store reject <event> "It reads your clipboard without saying so."
```

Then the Store tab lists Ports. Openspot tells you when an admin approves or rejects your spot, and
`openspot store releases` shows the state of each of your releases.

To take Ports out of the Store, choose Remove from Store in its menu, or run:

```sh norun
openspot store remove ports
```

Copies already installed stay. To list it again, publish a new version, which waits for an admin's approval.

The Store keeps a copy of its list, so it shows while your Mac is offline. To add a store of your own, or to replace the
default one, see [Choose the servers of Openspot](../use/change-settings.md#choose-the-servers-of-openspot).

## Add a shared spot

To add a shared spot, your friend double-clicks `Ports.spot`, drops it on the panel, or pastes it with `⌘V`. The Store opens at its page. It shows your readme, the
trust lines and Last Signed By, with your chop, your name, your short key and your versions. Show More lists each version and its signer.

The page is [the review](../use/review.md). Install adds the file as they saw it. A `.zip` of
the spot, as a messenger may send it, opens the same way; see [The layout](../reference/spot-file.md#the-layout).

`openspot spot add` takes the file, a folder, a git URL, or a link to one spot:

```sh
openspot spot add ~/Downloads/Ports.spot
openspot spot add https://github.com/owner/spots/tree/main/clock.spot
```

## Update and fork a spot

Each share of a change is the next version of Ports, and when your friend adds it, their Ports updates. An update that adds a use waits for their yes;
[Updates](../use/review.md#updates) says what else waits. People see the day of each version, never a hash.

- A spot you add is yours to change. When you share a spot that someone else signed, your release follows theirs and
  makes a fork.
- When the maker shares a release on top of yours, the people who have their spot take it as an update.

## Let someone else publish it

To let someone publish the next versions of your spot without you, add them as an author, then share or publish it once:

```sh norun
openspot author add ports @alice --yes
openspot spot publish ports --store
```

Their versions update your spot, under your name, and each shows who signed it. Only you can add or remove an author.
Someone who has an Openspot older than this keeps the version they have when an author publishes, until they update
Openspot.

## See also

- [Who made a spot](../use/review.md#who-made-a-spot) says what Openspot checks in a shared spot.
- [Other spots and the Store](../reference/commands-spots.md) lists `spot share`, `spot add` and the other commands.
