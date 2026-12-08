# Share your spot

You share Ports from [Your first spot](../first-spot.md) as one signed file, and a friend opens it to add Ports.

You can share a spot in two ways. Share gives you a `.spot` file to send to a friend. Publish writes your spot into a
store, such as a public GitHub repository, where anyone who adds that store finds it.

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

## Publish it to a store

Use this to offer your spot to everyone who adds your store, not to one friend. A store is a folder of spots or a public
GitHub repository, such as `github.com/you/spots`. To publish Ports into it, run:

```sh
openspot spot publish ports ~/Developer/spots
```

It signs as Share does, after Touch ID, and writes the signed folder, with `.openspot/`, over
`~/Developer/spots/ports.spot/`. Then commit and push it. Your friend adds the store with Add Store….

A spot copied into the store by hand doesn't install; see
[What a share writes](../reference/spot-file.md#what-a-share-writes).

## Add a shared spot

On the other side, your friend has `Ports.spot` in a message. To add a shared spot, your friend double-clicks
`Ports.spot`, drops it on the panel, or pastes it with `⌘V`. The Store opens at its page. It shows your readme, the
trust lines, and under Signed By your chop, your name and your versions, with each other signer below.

The page is [the review](../../TRUST.md#the-review-before-an-add). Install adds the file as they saw it. A `.zip` of
the spot, as a messenger may send it, opens the same way; see [The layout](../reference/spot-file.md#the-layout).

`openspot spot add` takes the file, a folder, a git URL, or a link to one spot:

```sh
openspot spot add ~/Downloads/Ports.spot
openspot spot add https://github.com/owner/spots/tree/main/clock.spot
```

## Update and fork a spot

You'll keep changing Ports after your friend has it, and each share of a change is its next version.
When people add a new version of a spot they have, it updates. An update that adds a use waits for their yes;
[Updates](../../TRUST.md#updates) says what else waits. People see the day of each version, never a hash.

- A spot you add is yours to change. When you share a spot that someone else signed, your release follows theirs and
  makes a fork.
- When the maker shares a release on top of yours, the people who have their spot take it as an update.

## See also

- [Signed releases](../../TRUST.md#signed-releases) says what Openspot checks in a shared spot.
- [Other spots and the Store](../reference/commands-spots.md) lists `spot share`, `spot add` and the other commands.
