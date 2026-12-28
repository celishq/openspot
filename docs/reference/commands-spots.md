# Other spots and the Store

These commands call other spots, and add, share and review spots, and use the Store:

```sh
openspot run picker.pick --out until
openspot spot list
openspot store update
```

| Noun     | Does                                              |
| -------- | ------------------------------------------------- |
| `run`    | Runs an action of another spot.                   |
| `pipe`   | Reads and sends the bytes of a pipe.              |
| `emit`   | Sends an event of your spot.                      |
| `spot`   | Adds, shares, publishes and removes spots.        |
| `server` | Keeps the spot servers whose spots you add.       |
| `store`  | Installs, updates and reviews spots of the Store. |
| `author` | Keeps who else may publish your spot.             |

## What each command needs

| Command          | Use       | In a read | Who      |
| ---------------- | --------- | --------- | -------- |
| `run`            | None      | Works     | Any spot |
| `pipe in`        | None      | Works     | Any spot |
| `pipe out`       | None      | Works     | Any spot |
| `emit`           | None      | Works     | Any spot |
| `spot list`      | None      | Works     | Any spot |
| `spot add`       | `spots`   | Fails     | Any spot |
| `spot browse`    | `network` | Works     | Any spot |
| `server list`    | None      | Works     | Any spot |
| `server add`     | `network` | Fails     | You      |
| `server remove`  | `network` | Fails     | You      |
| `spot allow`     | `spots`   | Fails     | You      |
| `spot remove`    | `spots`   | Fails     | Any spot |
| `spot delete`    | `spots`   | Fails     | Any spot |
| `spot stop`      | `spots`   | Fails     | Any spot |
| `spot float`     | None      | Fails     | Any spot |
| `spot edit`      | `spots`   | Fails     | Any spot |
| `spot prompt`    | `spots`   | Fails     | Any spot |
| `spot share`     | `spots`   | Fails     | Any spot |
| `spot choose`    | None      | Fails     | Any spot |
| `spot review`    | None      | Fails     | Any spot |
| `spot verify`    | None      | Works     | Any spot |
| `spot publish`   | `spots`   | Fails     | You      |
| `author list`    | None      | Works     | Any spot |
| `author add`     | `spots`   | Fails     | You      |
| `author remove`  | `spots`   | Fails     | You      |
| `store list`     | `spots`   | Works     | Any spot |
| `store get`      | `spots`   | Fails     | Any spot |
| `store update`   | `spots`   | Fails     | Any spot |
| `store revert`   | `spots`   | Fails     | Any spot |
| `store add`      | `spots`   | Works     | Any spot |
| `store open`     | None      | Fails     | Any spot |
| `store proposed` | `spots`   | Works     | Any spot |
| `store releases` | `spots`   | Works     | Any spot |
| `store approve`  | `spots`   | Fails     | Any spot |
| `store reject`   | `spots`   | Fails     | Any spot |
| `store remove`   | `spots`   | Fails     | Any spot |

## Talk to another spot

`run` and `emit` need the other spot in your `[bindings]`; see [Talk to other spots](../connect/other-spots.md).

<details>
<summary><code>run</code> — Runs an action of a spot you bind.</summary>

### run

`openspot run <binding>.<action> [<name>=<value>...] [--out <name>] [--stdin <name>]`

It waits, and prints the [`out=` block](protocol.md#the-answer) of the action.

| Argument         | Does                                                                                |
| ---------------- | ----------------------------------------------------------------------------------- |
| `<name>=<value>` | Gives the action one input.                                                         |
| `--out <name>`   | Prints only that output, one value a line, also after the bytes of a `pipe` output. |
| `--stdin <name>` | Reads that input from stdin.                                                        |

- When the action answers with a view, it shows over your sheet, but not in a read. Until the run ends, each call of
  that view has your spot's id in `input.openspot.for`.
- A `pipe` input of the action gets your stdin. A required one needs stdin from a pipe or a file.
- A `pipe` output of the action goes to your stdout in place of the `out=` block; see
  [Pipe through another spot](../connect/other-spots.md#pipe-through-another-spot).

</details>

<details>
<summary><code>pipe in</code> — Prints the bytes of the pipe input.</summary>

### pipe in

`openspot pipe in`

It prints the action's [`pipe` input](spot-toml.md#inputsname) byte for byte. It runs only in an action that `run`, an
attachment or a drop called, and ends with code 2 in an action with no `pipe` input.

</details>

<details>
<summary><code>pipe out</code> — Sends stdin as the pipe output.</summary>

### pipe out

`openspot pipe out`

It sends the bytes as the action's [`pipe` output](spot-toml.md#outputsname) to the stdout of `run`, or to the clipboard
after an attachment or a drop. It runs only in an action that one of these called, and ends with code 2 in an action
with no `pipe` output. When the reader quits early, it ends with code 141, as a command that a broken pipe ends does.

</details>

<details>
<summary><code>emit</code> — Sends one of your spot's events.</summary>

### emit

`openspot emit <event> [<name>=<value>...]`

The [event](spot-toml.md#eventsname) goes out and the command returns at once.
[Tell other spots what happened](../connect/other-spots.md#tell-other-spots-what-happened) shows it at work.

</details>

## Spots and the Store

<details>
<summary><code>spot list</code> — Lists each spot that the app loads.</summary>

### spot list

`openspot spot list [--core] [--json]`

Each spot is a record:

| Key                                   | Holds                                                                    |
| ------------------------------------- | ------------------------------------------------------------------------ |
| `item=`, `title=`, `icon=`, `detail=` | Its id, name, icon and detail.                                           |
| `remote=`                             | The address on a server that a remote spot runs.                         |
| `openKey=`, `floatKey=`               | The keys that open and float it.                                         |
| `places=`                             | The places it can show in.                                               |
| `inMenuBar=`                          | `true` when it's in the menu bar.                                        |
| `state=`                              | `ready`, `access`, `review`, or `unread` before Openspot has checked it. |
| `uses=`, `refused=`                   | Its uses, and those it was refused.                                      |
| `needs=`                              | Each macOS permission it needs that is denied or not asked yet.          |
| `last.<use>=`                         | The time of its last call of each use.                                   |
| `access.<use>=`, `maybe.<use>=`       | The permissions that the calls of a use need, or may need.               |

A `button=` block for each of its buttons and a `field=` block for each of its settings follow.

`--core` prints each spot that comes with Openspot in place of these, with `own=true` when a spot of your spots folder
takes its place.

</details>

<details>
<summary><code>spot add</code> — Adds a spot to your spots folder.</summary>

### spot add

`openspot spot add [git url | folder | file.spot | file.setup | link to one spot | address of a spot on a server] [--name <words>] [--yes] [--replace | --keep-both]`

It records the spot in `spots.lock`.

| Source                            | Adds                                                                                                                                                                                                                                                              |
| --------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| None                              | Each spot of `spots.lock` that is missing, at its commit. A spot of the Store comes at its newest release.                                                                                                                                                                                                         |
| A git URL                         | The spot, at its newest commit. A source that `spots.lock` has already updates its spot.                                                                                                                                                                          |
| A folder or a `.spot` file        | The spot. One that no one signed needs `--yes`, unless it's a folder whose name doesn't end in `.spot`.                                                                                                                                                               |
| A link to one spot                | The spot of an https address of a `.spot` file, or of a GitHub link to a `.spot` folder, such as `https://github.com/owner/spots/tree/main/clock.spot`. It must be signed, stays off the panel, and is fetched once. To take a newer version, add the link again. |
| A `.setup` file                   | A setup and the spots you don't have, without switching to it. A spot comes from the Store when the Store has it from the same author, else from the file. Without `--yes`, it prints what each spot can do and adds nothing.                                     |
| The address of a spot on a server | A remote spot, such as `https://example.com/spots/cities`, whose words go to that [server](../further/server.md).                                                                                                                                                 |

| Flag                       | Does                                                                                                                                                    |
| -------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `--yes`                    | Adds a spot that no one signed, and allows an update that needs a new use.                                                                                                                  |
| `--replace`, `--keep-both` | When your spots have its id, moves yours to the Trash first, or adds the new one under a new id. Only a link to one spot or a `.setup` file takes them. |
| `--name`                   | Names a remote spot. Its id comes from the name, so each name adds another one, and the same name again updates it.                                     |

Openspot reads the `spot.toml` of a remote spot authorized as you only as [`spot browse`](#spot-browse) is.

</details>

<details>
<summary><code>spot browse</code> — Lists the spots of a server.</summary>

### spot browse

`openspot spot browse <server | address of a spot on a server>`

It prints a `frame` whose `title` is the server's host, then an `item` for each spot, whose id is the address that
`spot add` takes, with its `title`, `detail` and `icon`.

```text
openspot spot browse http://localhost:8792
```

- The server is an `https` address, or `http` on `localhost`. Without `https://` or `http://`, Openspot adds the one
  that fits.
- For the address of one spot, it prints that spot's `item`, then a `field` for each of its settings, named
  `setting.<id>`, with its `title`, `type` and default `value`, and an `option` for each choice.
- A read is authorized as you only to a server you added with [`server add --authorize`](#server-add), or to a host that
  `authorize = true` names in the spot that runs it or, from Terminal, in one of your spots. Any other read goes as
  anyone, and lists no private spot; see [Keep a spot private](../further/server.md#keep-a-spot-private).
- When the server can't be reached, or answers anything but 200, it says why and ends with code 1.

</details>

<details>
<summary><code>server list</code> — Lists the spot servers you added.</summary>

### server list

`openspot server list`

Each is an `item`, whose id is its host, with `authorize=true` when each read of its spots is authorized as you.

</details>

<details>
<summary><code>server add</code> — Adds a spot server, read as anyone or authorized as you.</summary>

### server add

`openspot server add <server> [--authorize]`

The server is a host such as `example.com` or its address. With `--authorize`, each read of its spots is authorized as
you, so it can show you its private spots. To change that choice, add the server again.

</details>

<details>
<summary><code>server remove</code> — Removes a spot server you added.</summary>

### server remove

`openspot server remove <server>`

Each read of its spots then goes as anyone. Your remote spots on it stay, unless you remove the server in Remote spots.

</details>

<details>
<summary><code>spot allow</code> — Lets an added spot make one more use.</summary>

### spot allow

`openspot spot allow <id> <use>`

The use is one that its `spot.toml` doesn't name. The command records it in `spots.lock`, as an update with `--yes`
does.

</details>

<details>
<summary><code>spot remove</code> — Moves an added spot to the Trash.</summary>

### spot remove

`openspot spot remove <id>`

It takes a spot that `spot add` or `store get` added, and drops it from `spots.lock`. Its data stays.

</details>

<details>
<summary><code>spot delete</code> — Moves a spot's folder to the Trash.</summary>

### spot delete

`openspot spot delete <id>`

Remove in its `⌘K` menu does the same. Its data stays.

</details>

<details>
<summary><code>spot stop</code> — Ends a spot's program in the background.</summary>

### spot stop

`openspot spot stop <id>`

Stop in its `⌘K` menu does the same.

</details>

<details>
<summary><code>spot float</code> — Opens a spot in a float.</summary>

### spot float

`openspot spot float <id>`

The float opens at the pointer, and the panel closes. A float that's open comes to the front. Open in Float in its `⌘K` menu
does the same.

</details>

<details>
<summary><code>spot edit</code> — Opens the Edit sheet of a spot.</summary>

### spot edit

`openspot spot edit <id>`

It shows why a spot doesn't load, or its last failure. Edit in its `⌘K` menu does the same.

</details>

<details>
<summary><code>spot prompt</code> — Copies a prompt that changes a spot.</summary>

### spot prompt

`openspot spot prompt <id>`

The prompt is for a coding agent. A spot that comes with Openspot refuses it, and `spot edit`, `spot delete`,
`spot remove` and `prompt change` too.

</details>

<details>
<summary><code>spot share</code> — Shares a spot.</summary>

### spot share

`openspot spot share <id>`

Share in its `⌘K` menu does the same.

</details>

<details>
<summary><code>spot choose</code> — Drops chosen files on a spot.</summary>

### spot choose

`openspot spot choose <id>`

It asks for files, and drops them on a spot that takes them, as a press of its card does.

</details>

<details>
<summary><code>spot review</code> — Shows the whole text of a spot.</summary>

### spot review

`openspot spot review <id>`

It also shows what of the spot runs by itself. It takes a spot that comes with the app. For a spot of a store, it opens
its page in the Store, which shows the same review.

</details>

<details>
<summary><code>spot verify</code> — Checks the proof of a spot.</summary>

### spot verify

`openspot spot verify <file.spot | folder>`

It checks that each file is the one its last release signed, and that each release and account event is signed and
follows the one before. It prints who signed the spot, its version and what it was forked from, or the first fault.

</details>

<details>
<summary><code>spot publish</code> — Signs a spot and writes or uploads it.</summary>

### spot publish

`openspot spot publish <id | folder> [<folder>] [--store]`

It signs with the account of the app, and writes the signed folder into `<folder>`, such as one that your friends
import, in place of an older copy. The spot's own folder keeps only the id that Share writes.

- `--store` sends the release to the Store instead: it uploads each file and `proof.jsonl` that the Store's Blossom
  server lacks, posts the release to the relay, and prints its event id. When the Store already holds that release, it
  only prints the id.
- The Store lists a release once an admin approves it; see
  [Publish to the Store](../further/share.md#publish-to-the-store).

</details>

<details>
<summary><code>author list</code> — Lists the authors of a spot.</summary>

### author list

`openspot author list <id | folder> [--json]`

Each author in the [`[authors]`](spot-toml.md#authors) of the spot has its account ID as `item`, its name as `title`,
and `signed=false` while no release of the owner names it yet.

</details>

<details>
<summary><code>author add</code> — Lets another account publish your spot.</summary>

### author add

`openspot author add <id | folder> <handle | account id> [--yes]`

It takes a handle, such as `@alice`, or an account ID. It prints whose account that is, and adds it only with `--yes`.

- The author can publish once you share or publish the next version, whose release names it.
- Only the owner of the spot can change its authors.

</details>

<details>
<summary><code>author remove</code> — Removes an author of your spot.</summary>

### author remove

`openspot author remove <id | folder> <name | account id>`

The author can publish until you share or publish the next version.

</details>

<details>
<summary><code>store list</code> — Lists each spot of the store.</summary>

### store list

`openspot store list [--json]`

Each spot has `title=`, `icon=`, `detail=`, `size=`, `origin=` (`core`, `mine` or `store`), `added=`, `path=`, `store=`,
`sample=`, `updated=`, and a `readme=` for each line of its page.

- `step=` is `get`, or `added` once you have it.
- When two accounts publish a spot of one id, the later one shows under a new id, such as `ports-2`.
- `copy=` marks a spot whose update waits for `--yes` (`update`) and one you edited (`edited`).
- First, it updates each spot that `store get` installed and you didn't edit, when the newer version asks for nothing
  new.
- When it can't reach the Store, it still prints the spots it knows, says why, and ends with code 1.

</details>

<details>
<summary><code>store get</code> — Installs a spot of a store.</summary>

### store get

`openspot store get <id> [--yes] [--replace] [--keep-both]`

It copies the spot's folder into your spots folder, where search finds it, and leaves it off the panel.

| Flag          | Does                                                                                                                           |
| ------------- | ------------------------------------------------------------------------------------------------------------------------------ |
| `--yes`       | Installs a spot that the review would warn of. Without it, it prints the review.                                               |
| `--replace`   | When your spots have its id, moves yours to the Trash first.                                                                   |
| `--keep-both` | When your spots have its id, installs it under a new id, such as `ports-2`, whose own `openspot spot run ports` runs the copy. |

The spot is the approved release of its relay. Openspot fetches each file this Mac lacks by its sha256, checks each hash
and the proof, and records `store:<relay>#<event id>` in `spots.lock`.

</details>

<details>
<summary><code>store update</code> — Updates the spots that store get installed.</summary>

### store update

`openspot store update [<id>] [--yes]`

With no id, it updates each spot that `store get` installed. `store list` marks a spot with an update.

- An update is a newer approved version from the same account, whose proof holds each release you have. A release by
  another account, a fork, or one not yet approved is none.
- An update waits for `--yes` when it brings a new use, authorized host, binding, thing its code also does or run by
  itself, removes an action that another installed spot binds, or makes one of its inputs required with no default.
  Without `--yes`, it prints what the update adds.
- When the relay, a file or the proof fails, it says why, and keeps the version you have.
- A spot you edited, or one you imported from a folder or GitHub, takes no update.

</details>

<details>
<summary><code>store revert</code> — Puts the store's version in place of yours.</summary>

### store revert

`openspot store revert <id> [--yes]`

It moves a spot you edited to the Trash and installs its store's version. Its data stays. A version that asks for a new
use, binding or power needs `--yes`. Without it, it prints only what the version adds.

</details>

<details>
<summary><code>store add</code> — Fails: the relay is the only store.</summary>

### store add

`openspot store add <folder or link>`

It says to import the spots of the folder or the GitHub link with `openspot store open --file <folder or link>`.

</details>

<details>
<summary><code>store open</code> — Opens the Store tab of the Hub.</summary>

### store open

`openspot store open [<id> | <event>] [--search <query>] [--file <folder or link>]`

| Argument                  | Does                                                                                                                                 |
| ------------------------- | ------------------------------------------------------------------------------------------------------------------------------------ |
| `<id>`                    | Opens the page of a spot.                                                                                                            |
| `<event>`                 | Opens the page of a release that `store proposed` prints, with Approve and Reject in place of Get.                                   |
| `--search <query>`        | Puts its words in the search.                                                                                                        |
| `--file <folder or link>` | Opens the review of a folder of spots, a spot folder, a link to one spot, or a link to a public GitHub repository or a folder in it. |

- For an event, Openspot signs in to the relay with no Touch ID, fetches the release's files, checks its signatures,
  prints the folder that holds them, and installs nothing.
- For `--file`, such as `https://github.com/celishq/openspot/tree/main/examples`, Openspot lists each spot folder it
  finds, at any depth, and Get installs one after its review. It reads the folder or link once, and never checks it for
  an update.

A link opens the same places from a page or another app:

| Link                              | Opens                                                                                                                                      |
| --------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------ |
| `openspot://store/<id>`           | The page of a spot in the Store.                                                                                                           |
| `openspot://store?search=<words>` | The Store with the words in its search.                                                                                                    |
| `openspot://spot/<id>`            | The panel on a spot of yours.                                                                                                              |
| `openspot://install?from=<link>`  | The page of one spot, from an https address of a `.spot` file or a GitHub link to a `.spot` folder. Nothing is copied until you click Get. |

The Nightly build takes the same links, starting with `openspot-nightly://`.

</details>

<details>
<summary><code>store proposed</code> — Lists the proposed releases of the Store.</summary>

### store proposed

`openspot store proposed [--json]`

These are the releases that no admin approved or rejected yet, each with its event id, spot, title, version, author and
`tests`, whether it has tests. `--json` adds `created`, the time it was proposed in seconds since 1970.

Your account signs in to the Store's relay, with no Touch ID. Only an admin sees every proposed release, and any other
key only its own.

</details>

<details>
<summary><code>store releases</code> — Lists the newest release of each of your spots.</summary>

### store releases

`openspot store releases [--json]`

It covers each spot you own or are an author of, and prints the release's `spot`, `title`, `version`, `state` and
`event`. `--json` adds `account`, the id of the account that owns it. It needs no Touch ID.

`state` is `waiting`, `approved`, `rejected` or `removed`. A rejection adds `reason`, the admin's words, and so does a
removal by an admin.

</details>

<details>
<summary><code>store approve</code> — Approves a proposed release.</summary>

### store approve

`openspot store approve <event>`

Your account signs after Touch ID, and the Store then lists the release. The event id comes from `store proposed`.

- Only an admin of the Store can. For any other key, it prints the relay's refusal.
- The newest label of a release decides, so an approval after a rejection lists it again.

</details>

<details>
<summary><code>store reject</code> — Rejects a proposed release.</summary>

### store reject

`openspot store reject <event> <reason>`

Your account signs after Touch ID, and the release's author reads the reason. A rejection after an approval takes the
release off the Store. Only an admin of the Store can. For any other key, it prints the relay's refusal.

</details>

<details>
<summary><code>store remove</code> — Removes a spot from the Store.</summary>

### store remove

`openspot store remove <spot> [<reason>]`

It takes the id of the spot, and removes each of its releases up to the newest. Your account signs after Touch ID.

- Its owner can, and an admin can with a reason its owner reads. For any other key, it prints the relay's refusal.
- Copies already installed stay on each Mac. A new version is listed again once an admin approves it.

</details>
