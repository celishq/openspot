# Share your spot

You'll share Ports from [Your first spot](../first-spot.md) as one file that a friend opens.

## Write its page

`readme.md` in the spot's folder is the page people read about your spot, in the Store and before they add it:

```md
Lists the programs that listen on a port. Press a row to stop it.

![Ports in the panel](ports.png)
```

It's Markdown: headings, **bold**, _italics_, `code`, links, lists, quotes, code blocks, tables and rules. An image
line shows an image or a video, from the folder or the web. A first heading that repeats your spot's name is left out.
People can select the words, and Copy takes the whole readme as you wrote it. The Store shows `detail` of `spot.toml`
under the name, and your [samples](../build-and-check-a-spot.md#show-it-in-the-store) beside it.

## Share it

Press `⌘K` on your card, then choose Share (`⌘⇧C`). Or run:

```text
openspot spot share ports
```

Openspot signs a release with your account and copies `Ports.spot` to the clipboard. The panel shows Ready to share,
with the file to drag into a message and your account's stamp. The first time, it asks for a handle and makes your key.

- Openspot keeps the release. The first share writes an `id` into your `spot.toml`, and nothing else.
- A share of changed files adds the next version. A share with no change copies the file with its signer's stamp, and
  asks for no account and no Touch ID.
- The file holds every earlier version, so it proves who made each one; see [The .spot file](../reference/spot-file.md).
- It holds every file of the folder but the hidden ones and `tests/`, with the source of the program and each view;
  see [The program](../reference/spot-toml.md#the-program).
- It holds 25 MB at most by default. A bigger spot fails to share, and says so.
- Your files go as they are, so check them for secrets first.

To offer your spot in a store instead, publish it into a folder of spots or a public GitHub repository, such as
`github.com/you/spots`. Your friend adds it with the Import spot.

```text
openspot spot publish ports ~/Developer/spots
```

It signs as Share does, after Touch ID, and writes the signed folder, with `.openspot/`, over
`~/Developer/spots/ports.spot/`. Commit and push it. An install from a store needs the proof, so a spot copied there by
hand doesn't install.

## Add a shared spot

Your friend double-clicks `Ports.spot`, drops it on the panel, or pastes it with `⌘V`. The Store opens at its page:
your readme, the trust lines, and under Signed By your chop, your name and your versions, with each other signer below.

- The page is [the review](../../TRUST.md#the-review-before-an-add), and Install adds the file as they saw it: it refuses a
  file changed since.
- It installs into a folder named after the spot's id, and clears the quarantine of each program.
- A `.zip` that holds one spot, as a messenger may send it, opens the same way. A zip of several spots is refused.

`openspot spot add` takes the file, a folder, a git URL, or a link to one spot: an https address of a `.spot` file, or a
GitHub link to a `.spot` folder:

```text
openspot spot add ~/Downloads/Ports.spot
openspot spot add https://github.com/owner/spots/tree/main/clock.spot
```

## Updates and forks

- Adding a new version again updates the spot. An update that adds a use waits for a yes.
- An update signed by another account says so. Openspot adds no file that no one signed.
- A spot from a store updates by itself until it is edited. People see the day of each version, never a hash.
- A spot you add is yours to change. Your share of a spot that someone else signed follows their release, and makes a
  fork: its page lists you first, and marks the signer it came from.
- When the maker shares a release on top of yours, the people who have their spot take it as an update.

## Next

- [Signed releases](../../TRUST.md#signed-releases)
- [The openspot command](../reference/commands.md)
