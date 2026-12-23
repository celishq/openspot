# Check a spot before you add it

Before you add a spot, Openspot reads its code and shows you what it can do. It reads the code, not the readme. The
review warns you, but it never blocks the add. [Trust in Openspot](../../TRUST.md) says what each level means.

## Read the review

The review starts with the spot's level, then lists:

- **Uses**: what the spot says it uses, such as the clipboard or the network, or Uses nothing.
- **Runs on**: the server that runs the spot, when its program isn't on your Mac. Each word you give the spot, with what
  you typed or selected, goes to that server.
- **Permissions**: the macOS permissions that those uses need.
- **Authorizes as you to**: each server that the spot sends requests signed by your account. That server then knows they come
  from you. See [[uses.network]](../reference/spot-toml.md#usesnetwork).
- **Binds**: each other spot it can call. A bound spot that isn't installed and doesn't come with Openspot shows as not
  installed.
- **Also does**: what the code seems to do but doesn't name: `rm`, `screencapture`, the microphone or camera, and
  another program it starts. It leaves out what [the sandbox](../reference/sandbox.md) refuses, such as `curl` without
  the network.
- **Runs by itself**: what the spot runs without you, or Runs only when you use it.
- **Draws**: for a spot with [its own view](../further/views.md). Openspot builds the view from its source and checks
  that it only draws: it reads no file, reaches no site, starts no program and touches no memory directly. A view that
  does more fails to build and shows why. On a Mac without the Command Line Tools, Openspot can't check a view, so it
  draws the program the author built, and the spot has Full Access. Before you install the spot, Openspot runs none of
  its view and shows the spot's plain card.

A spot's page in the Hub says the same facts under What It Can Do, in four rows that every spot shows in the same order:

- **Reads** names each folder and each thing of yours the spot reads, such as your clipboard or the messages of its channels, or Nothing.
- **Sends** names each site, server or app it sends to, or Nothing.
- **Runs** says when it runs by itself, or Only when you use it.
- **Also** lists everything else it does, such as Copies to your clipboard or Deletes only its own files.

Each fact shows once, with the reason the spot gives for it and the mark of the macOS permission it needs. A spot with
Full Access reads everything you can and sends anywhere, so its page doesn't list what its code does one by one.

### A file Openspot can't show

The review names each file that Openspot can't show as text, such as the program of a compiled spot or a built view. It
says that such a file can do everything you can. For a built view, it also says that the source beside it may not
match.

A compiled spot runs the program in its folder, and Openspot can't prove that the program comes from its source.
[The program](../reference/spot-toml.md#the-program) says what a share and a fork hold and build, and
[The check](../reference/spot-file.md#the-check) why a program changed after signing fails.

## Install from a store

Get on a spot's page and `openspot store get` show the same review before Openspot copies the spot's folder.

- In the app, a spot's page is the review, so its Get copies at once. If the spot changed since the page showed it, the
  page shows it again and copies nothing.
- A spot you drag from the Store onto the panel installs at once, unless no one signed it, it has Full Access or it runs
  by itself. Then Openspot asks first, with its author and each of these warnings. Review opens its page, and Cancel adds
  nothing.
- If the spot's id clashes with one of yours, Openspot asks whether to replace yours or keep both.
- In Terminal, `openspot store get` prints the same review, and copies a spot it warns of only with `--yes`; see
  [`store get`](../reference/commands-spots.md#store-get).
- After you install a spot in the app, if it lacks a permission listed under Permissions, it opens its request in the
  panel.

## Updates

A spot that `store get` installed updates from the relay store. While its files are as they came, a newer version
applies when the Store or `openspot store list` reads the store, or when you run `openspot store update`.

A spot you imported from a folder or GitHub takes no update, since Openspot never reads the folder or checks GitHub
again. To take a newer version, import it again.

- The review of an update names only what the update adds.
- An update that asks for nothing new applies quietly.
- An update with a new use, authorize host, binding, Also does or Runs by itself waits for `--yes`. So does an update
  that removes an action another installed spot binds, or that makes one of its inputs required with no default. The
  review names each such spot.
- A spot you edited takes no update. `store list` marks it `edited`, and `openspot store revert` moves your copy to the
  Trash and puts the store's version in its place.

## A spot that had no review

A spot that runs on a schedule and reached your spots folder by hand, not by an install, had no review. Before its first
scheduled run, a toast asks you to allow it, and the run waits for your click. Openspot remembers your yes.

## Who made a spot

Each shared spot carries a signed record of its releases. Openspot checks it, so you know who made each version and that
its files are the ones they signed. [The .spot file](../reference/spot-file.md) explains what the record holds.

Openspot refuses a `.spot` file whose files don't match its last release. A spot that no one signed installs only after
you confirm it, since nothing shows who made it. A spot can't read anything from the record. The same rules apply to a
spot from the Store, to one you import from a folder or a GitHub repository, and to `openspot spot add` with a git URL. A
folder you add with `openspot spot add <folder>` installs without that question.

- A version counts on across signers, so a fork of Version 3 is Version 4.
- The review and the Store list every account that signed a release of the spot, the owner first. Each shows its chop,
  its name and the versions it signed. The account that the spot was forked from is marked.
- The account proves who signed. The handle, such as `tony@openspot.sh`, is only the signer's own claim, so two accounts
  can carry the same one. A spot opens and shows its handle with no network.
- A chop shows only when its files match the release. Otherwise, the Store shows a mark made from the account id. Adding
  a spot keeps the chop of each account in it, and never replaces a chop made on this Mac.
- An update installs itself only when the spot's owner, or an author the owner named, signed it and it follows the release you have. A release from
  another account, or one that doesn't follow yours, needs your yes.
- Once you add a spot, it's yours to change. Openspot checks it again only when you add a new version.

Your own account signs what you share; see [Manage your account](account.md).
