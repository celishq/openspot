# Share your spot

You'll share Ports from [Your first spot](../first-spot.md): a page about it, a picture with made-up ports, and one
file that a friend opens.

```text
ports.spot/
  spot.toml
  ports.sh
  readme.md
  samples/
    1-dev-servers.frame
```

## Write its page

`readme.md` is the page people read about your spot, in the Store and before they add it:

```md
Lists the programs that listen on a port, such as a server you forgot on :3000. Press a row to stop it.

![Ports in the panel](ports.png)

It runs `lsof` when you open it, and sends nothing over the network.
```

It is Markdown: headings, **bold**, _italics_, `code`, links, lists, quotes, code blocks, tables and rules. A picture
line, such as the one above, shows a picture or a video, from a file in the folder or a web address. A first heading
that repeats your spot's name is left out, since the page shows the name above it. A person can select the words, and Copy
takes the whole readme as you wrote it.

The Store shows `detail` from `spot.toml` under your spot's name:

```toml
title = "Ports"
icon = "network"
detail = "Stop what listens on a port"
```

## Show it with made-up data

`samples/1-dev-servers.frame` holds what your spot shows, with made-up ports:

```ini
item=4120
title=:3000
detail=node

item=812
title=:5432
detail=postgres
```

Your spot's page in the Store shows each sample side by side, and runs none of your code;
see [Show it in the Store](../build-and-check-a-spot.md#show-it-in-the-store).

## Share it

Press `⌘K` on your card, then Share (`⌘⇧C`). Or run:

```text
openspot spot share ports
```

Openspot signs a release of your spot with your account, and copies `Ports.spot` to the clipboard. The panel shows
Ready to share: the file, which you can drag into a message, and the stamp of your account. Paste it or drop it into a
message. The first time, the panel asks for a handle and makes your key, then shares.

- Openspot keeps the release, and writes only an `id` into your `spot.toml`, on the first share. Each share of changed
  files adds the next version, and a share with no change adds none: it copies the file with the stamp of the account
  that signed it, and asks for no account and no Touch ID.
- The file holds every earlier version too, so it proves who made each one; see [The .spot file](../reference/spot-file.md).
- With `share` in `spot.toml`, only the files it names go. Without it, the file leaves out hidden files and the
  `tests` folder. A share always holds the source of the program and of each view. A [compiled spot](swift.md) sends its
  built program too, a universal binary for Apple and Intel, and its views built, so your friend runs it without the
  developer tools. A share of a program built for one CPU type fails. A fork of it runs the same `build`.
- By default, a shared spot holds 25 MB at most. A bigger one fails to share and says so.
- Your files go as they are, so check them for secrets first.

To offer your spot in the Store instead, publish it into a folder of spots that your friend adds with Add Store…, or into
a public GitHub repository whose link you send, such as `github.com/you/spots`:

```text
openspot spot publish ports ~/Developer/spots
```

It signs the spot as Share does, after Touch ID in the app, and writes its signed folder, with `.openspot/`, into
`~/Developer/spots/ports.spot/`, in place of an older copy. Commit and push that folder. An install from a store needs
the proof, so a spot that you copy there by hand doesn't install.

## Add a shared spot

Your friend double-clicks `Ports.spot`, drops it on the panel, or pastes it into the panel with `⌘V`. The Store opens at its page, with your
readme, the trust lines, and under Signed By your chop, your name and the versions you signed, with each other signer below. Install shows the review first, and adds the file as they saw it: a file changed since is
refused. It installs into a folder named after the spot's id, such as `ports.spot`, and Openspot clears the quarantine of each program in it. A messenger such as Telegram may send the spot as a `.zip`: dropped on the panel, a zip that holds one spot opens the same way, and a zip of several spots is refused. [The review before an add](../../TRUST.md#the-review-before-an-add) lists what it shows. From the terminal, `openspot spot add` takes the file, a folder, a git URL, or a link to one spot: an https address of a `.spot` file, or a GitHub link to a `.spot` folder:

```text
openspot spot add ~/Downloads/Ports.spot
openspot spot add https://github.com/owner/spots/tree/main/clock.spot
```

When you share a new version, adding it again updates the spot. An update that adds a use waits for their yes. One
signed by another account says so, and Openspot adds no file that no one signed.

A spot you add is yours to change. When you share a spot that someone else signed, your release follows theirs, and
the spot becomes yours: a fork, whose page lists you first and marks the signer it was forked from. When its maker shares a release on top of
yours, the people who have their spot take it as an update.

A spot that a friend installs from a store updates from it by itself, until they edit it. They see the day of each
version, such as "Updated 3 Nov", never a hash.

## Next

- [Signed releases](../../TRUST.md#signed-releases)
- [The openspot command](../reference/commands.md)
