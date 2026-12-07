# Share your spot

You share a spot as one signed file. A friend opens it to add your spot.

You can share a spot in two ways. Share gives you a `.spot` file to send to a friend. Publish writes your spot into a
store, such as a public GitHub repository, where anyone who adds that store finds it.

## Write its page

People read `readme.md` in the spot's folder in the Store and before they add your spot. Ports from
[Your first spot](../first-spot.md) could say:

```md
Lists the programs that listen on a port. Press a row to stop it.

![Ports in the panel](ports.png)
```

It's Markdown: headings, **bold**, _italics_, `code`, links, lists, quotes, code blocks, tables and rules. An image
line shows an image or a video, from the folder or the web. A first heading that repeats your spot's name is left out.

People can select the words, and Copy takes the whole readme as you wrote it. The Store shows `detail` of `spot.toml`
under the name, and your [samples](../build-and-check-a-spot.md#show-it-in-the-store) beside it.

## Share it as a file

To share a spot, press `⌘K` on its card, then choose Share (`⌘⇧C`). You can also run:

```text
openspot spot share ports
```

Openspot signs a release with your account and copies `Ports.spot` to the clipboard. The panel shows Ready to share,
with the file to drag into a message and your account's stamp. The first time, it asks for a handle and makes your key.

Your files go as they are, so check them for secrets first. The file holds every file of the folder but the hidden ones
and `tests/`. That includes the source of the program and of each view; see
[The program](../reference/spot-toml.md#the-program).

- Openspot keeps the release. The first share writes an `id` into your `spot.toml`, and nothing else.
- A share of changed files adds the next version. A share with no change copies the file with its signer's stamp, and
  asks for no account and no Touch ID.
- The file holds every earlier version, so it proves who made each one; see [The .spot file](../reference/spot-file.md).
- A file holds 25 MB at most. A bigger spot fails to share, and says so.

## Publish it to a store

Use this to offer your spot to everyone who adds your store, not to one friend. A store is a folder of spots or a public
GitHub repository, such as `github.com/you/spots`. To publish Ports into it, run:

```text
openspot spot publish ports ~/Developer/spots
```

It signs as Share does, after Touch ID, and writes the signed folder, with `.openspot/`, over
`~/Developer/spots/ports.spot/`. Then commit and push it. Your friend adds the store with Add Store….

An install from a store needs the proof. A spot copied into the store by hand doesn't install.

## Add a shared spot

To add a shared spot, your friend double-clicks `Ports.spot`, drops it on the panel, or pastes it with `⌘V`. The Store
opens at its page. It shows your readme, the trust lines, and under Signed By your chop, your name and your versions,
with each other signer below.

- The page is [the review](../../TRUST.md#the-review-before-an-add). Install adds the file as they saw it, and refuses a
  file changed since.
- It installs into a folder named after the spot's id, and clears the quarantine of each program.
- A `.zip` that holds one spot, as a messenger may send it, opens the same way. A zip of several spots is refused.

`openspot spot add` takes the file, a folder, a git URL, or a link to one spot. A link is an https address of a `.spot`
file, or a GitHub link to a `.spot` folder:

```text
openspot spot add ~/Downloads/Ports.spot
openspot spot add https://github.com/owner/spots/tree/main/clock.spot
```

## Update and fork a spot

When people add a new version of a spot they have, it updates. An update that adds a use waits for their yes.

- An update signed by another account says so. Openspot adds no file that no one signed.
- A spot from a store updates by itself until it is edited. People see the day of each version, never a hash.
- A spot you add is yours to change. When you share a spot that someone else signed, your release follows theirs and
  makes a fork. Its page lists you first, and marks the signer it came from.
- When the maker shares a release on top of yours, the people who have their spot take it as an update.

## See also

- [Signed releases](../../TRUST.md#signed-releases) says what Openspot checks in a shared spot.
- [The openspot command](../reference/commands.md) lists `spot share`, `spot add` and the other commands.
