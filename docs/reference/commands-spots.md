# Other spots and the Store

These commands call other spots, and add, share and review spots, and use the Store:

```sh
openspot run picker.pick --out until
openspot spot list
openspot store update
```

Each command says the [use](spot-toml.md#uses) a spot needs for it, whether it works in a
[read](commands.md#the-commands-that-fail-in-a-read), and whether a spot can run it or only you, in Terminal.

| Noun     | Does                                              |
| -------- | ------------------------------------------------- |
| `run`    | Runs an action of another spot.                   |
| `pipe`   | Reads and sends the bytes of a pipe.              |
| `emit`   | Sends an event of your spot.                      |
| `spot`   | Adds, shares, publishes and removes spots.        |
| `server` | Keeps the spot servers whose spots you add.       |
| `store`  | Installs, updates and reviews spots of the Store. |
| `author` | Keeps who else may publish your spot.             |

## Talk to another spot

`run` and `emit` need the other spot in your `[bindings]`; see [Talk to other spots](../connect/other-spots.md).
`pipe in` and `pipe out` run in the action that `run` calls, or that people run on an attachment or a drop.

<details>
<summary><code>run</code> — Runs an action of a spot you bind.</summary>

### run

`openspot run <binding>.<action> [<name>=<value>...] [--out <name>] [--stdin <name>]`

Needs no use. Works in a read. Any spot can run it.

Runs an action of a spot you bind, waits, and prints its [`out=` block](protocol.md#the-answer).

| Argument           | Does                                                                               |
| ------------------ | ---------------------------------------------------------------------------------- |
| `<name>=<value>`   | Gives the action one input.                                                        |
| `--out <name>`     | Prints only that output, one value a line, also after the bytes of a `pipe` output. |
| `--stdin <name>`   | Reads that input from stdin.                                                       |

- The action it runs can't show a view in a read.
- When the action answers with a view, the view shows over your sheet. Until the run ends, each call of that view has
  your spot's id in `input.openspot.for`.
- When the action has a `pipe` input, your stdin goes to it. A required one needs stdin from a pipe or a file.
- When the action has a `pipe` output, its bytes go to your stdout in place of the `out=` block.
- [Pipe through another spot](../connect/other-spots.md#pipe-through-another-spot) shows both at work.

</details>

<details>
<summary><code>pipe in</code> — Prints the bytes of the pipe input.</summary>

### pipe in

`openspot pipe in`

Needs no use. Works in a read. Any spot can run it.

Prints the bytes of the action's [`pipe` input](spot-toml.md#inputsname), byte for byte.

- It runs only in an action that `run`, an attachment or a drop called, and exits 2 in an action with no `pipe` input.

</details>

<details>
<summary><code>pipe out</code> — Sends stdin as the pipe output.</summary>

### pipe out

`openspot pipe out`

Needs no use. Works in a read. Any spot can run it.

Sends its stdin, byte for byte, as the action's [`pipe` output](spot-toml.md#outputsname) to the stdout of `run`, or
to the clipboard after an attachment or a drop.

- It runs only in an action that `run`, an attachment or a drop called, and exits 2 in an action with no `pipe` output.
- When the reader of that stdout quits early, it exits 141, as a command that a broken pipe ends does.

</details>

<details>
<summary><code>emit</code> — Sends one of your spot's events.</summary>

### emit

`openspot emit <event> [<name>=<value>...]`

Needs no use. Works in a read. Any spot can run it.

Sends one of your spot's [events](spot-toml.md#eventsname) and returns at once.
[Tell other spots what happened](../connect/other-spots.md#tell-other-spots-what-happened) shows it at work.

</details>

## Spots and the Store

<details>
<summary><code>spot list</code> — Lists each spot that the app loads.</summary>

### spot list

`openspot spot list [--core] [--json]`

Needs no use. Works in a read. Any spot can run it.

Prints an `item=<id>` record for each spot that the app loads.

| Flag     | Does                                                                                         |
| -------- | -------------------------------------------------------------------------------------------- |
| `--core` | Prints each spot that comes with Openspot, with `own=true` when a spot of your spots folder takes its place, and `own=false` when none does. |
| `--json` | Prints JSON.                                                                                 |

| Key             | Holds                                                                     |
| --------------- | ------------------------------------------------------------------------- |
| `remote=`       | The address of the spot on a server that a remote spot runs.              |
| `openKey=`, `floatKey=` | The keys that open and float it.                                  |
| `places=`       | The places it can show in.                                                |
| `inMenuBar=`    | `true` when it's in the menu bar.                                         |
| `state=`        | `ready`, `access`, `review`, or `unread` before Openspot has checked it.  |
| `uses=`         | Its uses.                                                                 |
| `needs=`        | Each macOS permission it needs that is denied or not asked yet.           |
| `refused=`      | The uses it was refused.                                                  |
| `last.<use>=`   | The time of its last call of each use.                                    |
| `access.<use>=` | The permissions that the calls of a use need.                             |
| `maybe.<use>=`  | The permissions that the calls of a use may need.                         |

Without `--core`, a `button=` block for each of its buttons and a `field=` block for each of its settings follow.

</details>

<details>
<summary><code>spot add</code> — Adds a spot to your spots folder.</summary>

### spot add

`openspot spot add [git url | folder | file.spot | file.setup | link to one spot | address of a spot on a server] [--name <words>] [--yes] [--replace | --keep-both]`

Needs `spots`. Fails in a read. Any spot can run it.

Adds a spot to your spots folder and records it in `spots.lock`.

| Flag          | Does                                                    |
| ------------- | ------------------------------------------------------- |
| `--yes`       | Allows an update that needs a new use.                  |
| `--replace`   | When your spots have its id, moves yours to the Trash first. |
| `--keep-both` | When your spots have its id, adds it under a new id.    |

`--replace` and `--keep-both` work only with a link to one spot or a `.setup` file.

- A folder installs without the question that Openspot asks before it adds a spot no one signed.
- A git spot comes at its newest commit. A source that `spots.lock` has already updates its spot.
- With no source, it adds each spot of `spots.lock` that is missing, at its commit.
- A `.setup` file adds a setup and the spots you don't have, without switching to it. With no `--yes`, it prints what each
  spot can do and adds nothing. A spot comes from the Store when the Store has it from the same author, else from the file.
- A link to one spot is an https address of a `.spot` file, or a GitHub link to a `.spot` folder, such as
  `https://github.com/owner/spots/tree/main/clock.spot`. Openspot adds it only when someone signed it, leaves it off
  the panel, and fetches it once. To take a newer version, add the link again.
- The address of a spot on a server ends in `/spots/<id>`, such as `https://example.com/spots/cities`. Openspot reads its
  `spot.toml` there, authorized as you only as [`spot browse`](#spot-browse) is, and writes the address in its `main`, so each word goes to the server. `--name` gives the spot your
  name, and its id comes from that name, so each name adds another remote spot of the same spot, and the same name again
  updates it; see
  [Run your spot on a server](../further/server.md).

</details>

<details>
<summary><code>spot browse</code> — Lists the spots of a server.</summary>

### spot browse

`openspot spot browse <server | address of a spot on a server>`

Needs `network`. Works in a read. Any spot can run it.

Prints a `frame` whose `title` is the server's host, then an `item` for each spot of the server, whose id is the
spot's address, with its `title`, `detail` and `icon`. To make a spot of one, pass its address to `spot add`. The server is an `https` address, or `http` on `localhost`, such as `https://example.com`. Without `https://` or
`http://`, Openspot reads it over `https`, or over `http` on `localhost`, so `localhost:8792` works.

```text
openspot spot browse http://localhost:8792
```

Given the address of one spot, it prints that spot's `item`, with its `title` and `detail`, then a `field` for each of
its settings, named `setting.<id>`, with its `title`, `type` and default `value`, and an `option` for each choice.

A read is authorized as you only to a server that you added with [`server add --authorize`](#server-add), or whose
host is given `authorize = true` by the spot that runs it or, from Terminal, by one of your spots, so a server
lists a private spot only to an account whose role opens it. Any other read goes as anyone. See
[Keep a spot private](../further/server.md#keep-a-spot-private).

- When the server can't be reached, or answers anything but 200, it says why and ends with code 1.

</details>

<details>
<summary><code>server list</code> — Lists the spot servers you added.</summary>

### server list

`openspot server list`

Needs no use. Works in a read. Any spot can run it.

Prints an `item` for each spot server you added, whose id is its host, with `authorize=true` when each read of its spots is
authorized as you.

</details>

<details>
<summary><code>server add</code> — Adds a spot server, read as anyone or authorized as you.</summary>

### server add

`openspot server add <server> [--authorize]`

Needs `network`. Fails in a read. Only you can run it.

Keeps the spot server, a host such as `example.com` or its address. With `--authorize`, each read of its spots, such as by
[`spot browse`](#spot-browse), is authorized as you, so the server can show you its private spots. Without it, a read
goes as anyone. Adding a spot server again changes that choice. Openspot's own spots can run it too, such as Remote spots.

</details>

<details>
<summary><code>server remove</code> — Removes a spot server you added.</summary>

### server remove

`openspot server remove <server>`

Needs `network`. Fails in a read. Only you can run it.

Forgets the spot server, so each read of its spots goes as anyone. Your remote spots on it stay; Remote spots removes them
with it.

</details>

<details>
<summary><code>spot allow</code> — Lets an added spot make one more use.</summary>

### spot allow

`openspot spot allow <id> <use>`

Needs `spots`. Fails in a read. Only you can run it.

Lets a spot that `spot add` added make the calls of a use that its `spot.toml` doesn't name, and records the use in
`spots.lock`, as an update with `--yes` does.

</details>

<details>
<summary><code>spot remove</code> — Moves an added spot to the Trash.</summary>

### spot remove

`openspot spot remove <id>`

Needs `spots`. Fails in a read. Any spot can run it.

Moves a spot that `spot add` or `store get` added to the Trash, and drops it from `spots.lock`. Its data stays.

</details>

<details>
<summary><code>spot delete</code> — Moves a spot's folder to the Trash.</summary>

### spot delete

`openspot spot delete <id>`

Needs `spots`. Fails in a read. Any spot can run it.

Moves a spot's folder to the Trash, as Remove in its ⌘K menu does. Its data stays.

</details>

<details>
<summary><code>spot stop</code> — Ends a spot's program in the background.</summary>

### spot stop

`openspot spot stop <id>`

Needs `spots`. Fails in a read. Any spot can run it.

Ends the program that a spot left running in the background, as Stop in its ⌘K menu does.

</details>

<details>
<summary><code>spot edit</code> — Opens the Edit sheet of a spot.</summary>

### spot edit

`openspot spot edit <id>`

Needs `spots`. Fails in a read. Any spot can run it.

Opens the Edit sheet of a spot, as Edit in its ⌘K menu does. It shows why a spot doesn't load, or its last failure.

</details>

<details>
<summary><code>spot prompt</code> — Copies a prompt that changes a spot.</summary>

### spot prompt

`openspot spot prompt <id>`

Needs `spots`. Fails in a read. Any spot can run it.

Copies a prompt that asks a coding agent to change a spot.

- A spot that comes with Openspot refuses it, and `spot edit`, `spot delete`, `spot remove` and `prompt change` too.

</details>

<details>
<summary><code>spot share</code> — Shares a spot.</summary>

### spot share

`openspot spot share <id>`

Needs `spots`. Fails in a read. Any spot can run it.

Shares a spot, as Share in its ⌘K menu does.

</details>

<details>
<summary><code>spot choose</code> — Drops chosen files on a spot.</summary>

### spot choose

`openspot spot choose <id>`

Needs no use. Fails in a read. Any spot can run it.

Asks for files, and drops the chosen ones on a spot that takes them, as a press of its card does.

</details>

<details>
<summary><code>spot review</code> — Shows the whole text of a spot.</summary>

### spot review

`openspot spot review <id>`

Needs no use. Fails in a read. Any spot can run it.

Shows the whole text of a spot that comes with the app, and what of it runs by itself. For a spot of a store, it opens
its page in the Store, which shows the same review above its Install.

</details>

<details>
<summary><code>spot verify</code> — Checks the proof of a spot.</summary>

### spot verify

`openspot spot verify <file.spot | folder>`

Needs no use. Works in a read. Any spot can run it.

Checks the proof of a spot: that each file is the one its last release signed, and that each release and account event
is signed and follows the one before. It prints who signed it, its version and what it was forked from, or the first
fault.

</details>

<details>
<summary><code>spot publish</code> — Signs a spot and writes or uploads it.</summary>

### spot publish

`openspot spot publish <id | folder> [<folder>] [--store]`

Needs `spots`. Fails in a read. Only you can run it.

Signs a spot, by its id or its folder, as Share does, with the account of the app, and writes its signed folder into a
folder, such as one that your friends import, in place of an older copy.

| Flag      | Does                                                                                          |
| --------- | --------------------------------------------------------------------------------------------- |
| `--store` | In place of a folder, uploads each file and `proof.jsonl` that the Store's Blossom server lacks, posts the release to the Store's relay, and prints its event id. When the Store already holds that release, it only prints its event id. |

- A release to the Store is proposed until an admin approves it; see
  [Publish to the Store](../further/share.md#publish-to-the-store).
- Its own folder keeps only the id that Share writes.

</details>

<details>
<summary><code>author list</code> — Lists the authors of a spot.</summary>

### author list

`openspot author list <id | folder> [--json]`

Needs no use. Works in a read. Any spot can run it.

Prints each author in the [`[authors]`](spot-toml.md#authors) of a spot: its account ID as `item`, its name as `title`,
and `signed=false` while no release of the owner names it yet.

</details>

<details>
<summary><code>author add</code> — Lets another account publish your spot.</summary>

### author add

`openspot author add <id | folder> <handle | account id> [--yes]`

Needs `spots`. Fails in a read. Only you can run it.

Adds an author to the `[authors]` of a spot, by a handle, such as `@alice`, or an account ID. It prints whose account
that is, and adds it only with `--yes`.

- The author can publish once you share or publish the next version, whose release names it.
- Only the owner of the spot can change its authors.

</details>

<details>
<summary><code>author remove</code> — Removes an author of your spot.</summary>

### author remove

`openspot author remove <id | folder> <name | account id>`

Needs `spots`. Fails in a read. Only you can run it.

Removes an author from the `[authors]` of a spot. The author can publish until you share or publish the next version.

</details>

<details>
<summary><code>store list</code> — Lists each spot of the store.</summary>

### store list

`openspot store list [--json]`

Needs `spots`. Works in a read. Any spot can run it.

Prints each spot of the store and its `step=`: `get`, or `added` once you have it. `--json` prints JSON.

- Each also has its `title=`, `icon=`, `detail=`, `size=`, `origin=` (`core`, `mine` or `store`), `added=`, `path=`,
  `store=`, `sample=`, `updated=`, and a `readme=` for each line of its page.
- `copy=` marks a spot whose update waits for `--yes` (`update`) and one you edited (`edited`).
- First it updates each spot that `store get` installed and you didn't edit, when its store has a newer version that
  asks for nothing new.

</details>

<details>
<summary><code>store get</code> — Installs a spot of a store.</summary>

### store get

`openspot store get <id> [--yes] [--replace] [--keep-both]`

Needs `spots`. Fails in a read. Any spot can run it.

Installs a spot of a store: copies its folder into your spots folder, where search finds it, and leaves it off the
panel.

| Flag          | Does                                                                                 |
| ------------- | ------------------------------------------------------------------------------------ |
| `--yes`       | Installs a spot that the review would warn of. Without it, it prints the review.     |
| `--replace`   | When your spots have its id, moves yours to the Trash first.                         |
| `--keep-both` | When your spots have its id, installs it under a new id, such as `ports-2`, and its own `openspot spot run ports` runs the copy. |

- A spot of the Store comes from its relay's approved release. Openspot fetches each of its files by its sha256, reuses
  the ones this Mac has, checks each hash and the proof, and records `store:<relay>#<event id>` in `spots.lock`.

</details>

<details>
<summary><code>store update</code> — Updates the spots that store get installed.</summary>

### store update

`openspot store update [<id>] [--yes]`

Needs `spots`. Fails in a read. Any spot can run it.

Updates a spot that `store get` installed, or each such spot with no id. `store list` shows `copy=update` on each spot
with an update.

| Flag    | Does                                                                          |
| ------- | ----------------------------------------------------------------------------- |
| `--yes` | Takes an update that asks for a new use, binding or power. Without it, it prints only what the update adds. |

- An update is a newer approved version from the same account, whose proof holds each release you have. A release by
  another account, a fork, or one not yet approved is no update.
- It fetches, checks and records the new version as `store get` does.
- When the relay, a file or the proof fails, the update stops, prints why, and keeps the version you have.
- Only a spot of the Store takes an update. A spot you imported from a folder or GitHub takes none, and Openspot reads
  the folder or asks GitHub nothing.
- An update waits for `--yes` when it brings a new use, authorized host, binding, thing its code also does or run by itself. So does
  one that removes an action another installed spot binds, or that makes one of its inputs required with no default.
- A spot you edited takes no update.

</details>

<details>
<summary><code>store revert</code> — Puts the store's version in place of yours.</summary>

### store revert

`openspot store revert <id> [--yes]`

Needs `spots`. Fails in a read. Any spot can run it.

Moves a spot you edited to the Trash and installs the version of its store in its place. Its data stays.

| Flag    | Does                                                                          |
| ------- | ----------------------------------------------------------------------------- |
| `--yes` | Takes a version that asks for a new use, binding or power. Without it, it prints only what the version adds. |

</details>

<details>
<summary><code>store add</code> — Fails: the relay is the only store.</summary>

### store add

`openspot store add <folder or link>`

Needs `spots`. Works in a read. Any spot can run it.

Adds nothing, since the relay store is Openspot's only store. It fails and says to import the spots of the folder or
the GitHub link with `openspot store open --file <folder or link>`.

</details>

<details>
<summary><code>store open</code> — Opens the Store tab of the Hub.</summary>

### store open

`openspot store open [<id> | <event>] [--search <query>] [--file <folder or link>]`

Needs no use. Fails in a read. Any spot can run it.

Opens the Store tab of the Hub.

| Argument                | Does                                                                     |
| ----------------------- | ------------------------------------------------------------------------ |
| `<id>`                  | Opens the page of a spot.                                                |
| `<event>`               | Opens the page of a release that `store proposed` prints, with Approve and Reject in place of Get. |
| `--search <query>`      | Puts its words in the search.                                            |
| `--file <folder or link>` | Opens the review of a folder of spots, a spot folder, a link to one spot, or a link to a public GitHub repository or a folder in it. |

- For an event, Openspot signs in to the relay with no Touch ID, fetches the release's files, checks its signatures,
  prints the folder that holds them, and installs nothing.
- For `--file`, such as `https://github.com/celishq/openspot/tree/main/examples`, Openspot reads a folder or fetches a
  GitHub link once, and lists each spot folder in it, at any depth. Get installs a spot after its review. Openspot
  never reads the folder or checks the link for an update.

A link opens the same places from a page or another app:

| Link                              | Opens                                                                    |
| --------------------------------- | ------------------------------------------------------------------------ |
| `openspot://store/<id>`           | The page of a spot in the Store.                                         |
| `openspot://store?search=<words>` | The Store with the words in its search.                                  |
| `openspot://spot/<id>`            | The panel on a spot of yours.                                            |
| `openspot://install?from=<link>`  | The page of one spot, from an https address of a `.spot` file or a GitHub link to a `.spot` folder. Nothing is copied until you click Get. |

The Nightly build takes the same links, starting with `openspot-nightly://`.

</details>

<details>
<summary><code>store proposed</code> — Lists the proposed releases of the Store.</summary>

### store proposed

`openspot store proposed [--json]`

Needs `spots`. Works in a read. Any spot can run it.

Prints each proposed release of the Store, one that no admin approved or rejected yet, with its event id, spot, title,
version, author and `tests`, whether it has tests.

| Flag     | Does                                                                         |
| -------- | ---------------------------------------------------------------------------- |
| `--json` | Prints JSON, each release with `created`, the time it was proposed in seconds since 1970. |

- Your account signs in to the Store's relay, with no Touch ID, since only an admin sees a proposed release. A key that
  isn't an admin's sees only its own releases.

</details>

<details>
<summary><code>store releases</code> — Lists the newest release of each spot.</summary>

### store releases

`openspot store releases [--json]`

Needs `spots`. Works in a read. Any spot can run it.

Prints the newest release of each spot you own or are an author of: its `spot`, `title`, `version`, `state` and `event`. `--json` prints
JSON.

- `state` is `waiting`, `approved`, `rejected` or `removed`. A rejection adds `reason`, the admin's words, and so does
  a removal by an admin.
- It needs no Touch ID.

</details>

<details>
<summary><code>store approve</code> — Approves a proposed release.</summary>

### store approve

`openspot store approve <event>`

Needs `spots`. Fails in a read. Any spot can run it.

Approves a release by the event id that `store proposed` prints, signed by your account after Touch ID, so the Store
lists it.

- Only an admin of the Store can. For any other key, it prints the relay's refusal.
- An approval after a rejection lists the release again, since the newest label of a release decides.

</details>

<details>
<summary><code>store reject</code> — Rejects a proposed release.</summary>

### store reject

`openspot store reject <event> <reason>`

Needs `spots`. Fails in a read. Any spot can run it.

Rejects a release by its event id, signed by your account after Touch ID, so the Store doesn't list it. Its author
reads the reason.

- Only an admin of the Store can. For any other key, it prints the relay's refusal.
- A rejection after an approval takes the release off the Store.

</details>

<details>
<summary><code>store remove</code> — Removes a spot from the Store.</summary>

### store remove

`openspot store remove <spot> [<reason>]`

Needs `spots`. Fails in a read. Any spot can run it.

Removes a spot from the Store by its id, each of its releases up to the newest, signed by your account after Touch ID.

- Its owner can, and an admin can with a reason its owner reads. For any other key, it prints the relay's refusal.
- Copies already installed stay on each Mac.
- A new version is listed again once an admin approves it.

</details>

