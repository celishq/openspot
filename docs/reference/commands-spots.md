# Other spots and the Store

These commands call other spots, and add, share and review spots, and use the Store:

```sh
openspot run picker.pick --out until
openspot spot list
openspot store update
```

Use is the [use](spot-toml.md#uses) that a spot needs for the command, In a read says whether it runs in a
[read](commands.md#the-commands-that-fail-in-a-read), and Only you means that a spot can't run it, only you in Terminal.

| Command | What it does | Use | In a read | Who can run it |
| --- | --- | --- | --- | --- |
| [`run`](#run) | Runs an action of a spot you bind. | None | Works | Any spot |
| [`pipe in`](#pipe-in) | Prints the bytes of the pipe input. | None | Works | Any spot |
| [`pipe out`](#pipe-out) | Sends stdin as the pipe output. | None | Works | Any spot |
| [`emit`](#emit) | Sends one of your spot's events. | None | Works | Any spot |
| [`spot list`](#spot-list) | Lists each spot that the app loads. | None | Works | Any spot |
| [`spot add`](#spot-add) | Adds a spot to your spots folder. | `spots` | Fails | Any spot |
| [`spot allow`](#spot-allow) | Lets an added spot make one more use. | `spots` | Fails | Only you |
| [`spot remove`](#spot-remove) | Moves an added spot to the Trash. | `spots` | Fails | Any spot |
| [`spot delete`](#spot-delete) | Moves a spot's folder to the Trash. | `spots` | Fails | Any spot |
| [`spot stop`](#spot-stop) | Ends a spot's program in the background. | `spots` | Fails | Any spot |
| [`spot edit`](#spot-edit) | Opens the Edit sheet of a spot. | `spots` | Fails | Any spot |
| [`spot prompt`](#spot-prompt) | Copies a prompt that changes a spot. | `spots` | Fails | Any spot |
| [`spot share`](#spot-share) | Shares a spot. | `spots` | Fails | Any spot |
| [`spot choose`](#spot-choose) | Drops chosen files on a spot. | None | Fails | Any spot |
| [`spot review`](#spot-review) | Shows the whole text of a spot. | None | Fails | Any spot |
| [`spot verify`](#spot-verify) | Checks the proof of a spot. | None | Works | Any spot |
| [`spot publish`](#spot-publish) | Signs a spot and writes or uploads it. | `spots` | Fails | Only you |
| [`store list`](#store-list) | Lists each spot of the store. | `spots` | Works | Any spot |
| [`store get`](#store-get) | Installs a spot of a store. | `spots` | Fails | Any spot |
| [`store update`](#store-update) | Updates the spots that store get installed. | `spots` | Fails | Any spot |
| [`store revert`](#store-revert) | Puts the store's version in place of yours. | `spots` | Fails | Any spot |
| [`store add`](#store-add) | Fails: the relay is the only store. | `spots` | Works | Any spot |
| [`store open`](#store-open) | Opens the Store tab of the Hub. | None | Fails | Any spot |
| [`store proposed`](#store-proposed) | Lists the proposed releases of the Store. | `spots` | Works | Any spot |
| [`store releases`](#store-releases) | Lists the newest release of each spot. | `spots` | Works | Any spot |
| [`store approve`](#store-approve) | Approves a proposed release. | `spots` | Fails | Any spot |
| [`store reject`](#store-reject) | Rejects a proposed release. | `spots` | Fails | Any spot |

## Talk to another spot

`run` and `emit` need the other spot in your `[bindings]`; see [Talk to other spots](../connect/other-spots.md).
`pipe in` and `pipe out` run in the action that `run` calls, or that people run on an attachment or a drop.

### run

`openspot run <binding>.<action> [<name>=<value>...] [--out <name>] [--stdin <name>]`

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

### pipe in

`openspot pipe in`

Prints the bytes of the action's [`pipe` input](spot-toml.md#inputsname), byte for byte.

- It runs only in an action that `run`, an attachment or a drop called, and exits 2 in an action with no `pipe` input.

### pipe out

`openspot pipe out`

Sends its stdin, byte for byte, as the action's [`pipe` output](spot-toml.md#outputsname) to the stdout of `run`, or
to the clipboard after an attachment or a drop.

- It runs only in an action that `run`, an attachment or a drop called, and exits 2 in an action with no `pipe` output.
- When the reader of that stdout quits early, it exits 141, as a command that a broken pipe ends does.

### emit

`openspot emit <event> [<name>=<value>...]`

Sends one of your spot's [events](spot-toml.md#eventsname) and returns at once.
[Tell other spots what happened](../connect/other-spots.md#tell-other-spots-what-happened) shows it at work.

## Spots and the Store

### spot list

`openspot spot list [--core] [--json]`

Prints an `item=<id>` record for each spot that the app loads.

| Flag     | Does                                                                                         |
| -------- | -------------------------------------------------------------------------------------------- |
| `--core` | Prints each spot that comes with Openspot, with `own=` when a spot of your spots folder takes its place. |
| `--json` | Prints JSON.                                                                                 |

| Key             | Holds                                                                     |
| --------------- | ------------------------------------------------------------------------- |
| `state=`        | `ready`, `access` or `review`.                                            |
| `uses=`         | Its uses.                                                                 |
| `needs=`        | Each macOS permission it needs that is denied or not asked yet.           |
| `refused=`      | The uses it was refused.                                                  |
| `last.<use>=`   | The time of its last call of each use.                                    |
| `access.<use>=` | The permissions that the calls of a use need.                             |
| `maybe.<use>=`  | The permissions that the calls of a use may need.                         |

### spot add

`openspot spot add [git url | folder | file.spot | link to one spot] [--yes] [--replace | --keep-both]`

Adds a spot to your spots folder and records it in `spots.lock`.

| Flag          | Does                                                    |
| ------------- | ------------------------------------------------------- |
| `--yes`       | Allows an update that needs a new use.                  |
| `--replace`   | When your spots have its id, moves yours to the Trash first. |
| `--keep-both` | When your spots have its id, adds it under a new id.    |

- A git spot comes at its newest commit. A source that `spots.lock` has already updates its spot.
- With no source, it adds each spot of `spots.lock` that is missing, at its commit.
- A link to one spot is an https address of a `.spot` file, or a GitHub link to a `.spot` folder, such as
  `https://github.com/owner/spots/tree/main/clock.spot`. Openspot adds it only when someone signed it, leaves it off
  the panel, and fetches it once. To take a newer version, add the link again.

### spot allow

`openspot spot allow <id> <use>`

Lets a spot that `spot add` added make the calls of a use that its `spot.toml` doesn't name, and records the use in
`spots.lock`, as an update with `--yes` does.

### spot remove

`openspot spot remove <id>`

Moves a spot that `spot add` or `store get` added to the Trash, and drops it from `spots.lock`. Its data stays.

### spot delete

`openspot spot delete <id>`

Moves a spot's folder to the Trash, as Remove in its ⌘K menu does. Its data stays.

### spot stop

`openspot spot stop <id>`

Ends the program that a spot left running in the background, as Stop in its ⌘K menu does.

### spot edit

`openspot spot edit <id>`

Opens the Edit sheet of a spot, as Edit in its ⌘K menu does, or a file that doesn't load in the text editor.

### spot prompt

`openspot spot prompt <id>`

Copies a prompt that asks a coding agent to change a spot.

- A spot that comes with Openspot refuses it, and `spot edit`, `spot delete`, `spot remove` and `prompt change` too.

### spot share

`openspot spot share <id>`

Shares a spot, as Share in its ⌘K menu does.

### spot choose

`openspot spot choose <id>`

Asks for files, and drops the chosen ones on a spot that takes them, as a press of its card does.

### spot review

`openspot spot review <id>`

Shows the whole text of a spot that comes with the app, and what of it runs by itself. For a spot of a store, it opens
its page in the Store, which shows the same review above its Install.

### spot verify

`openspot spot verify <file.spot | folder>`

Checks the proof of a spot: that each file is the one its last release signed, and that each release and account event
is signed and follows the one before. It prints who signed it, its version and what it was forked from, or the first
fault.

### spot publish

`openspot spot publish <id | folder> [<folder>] [--store]`

Signs a spot, by its id or its folder, as Share does, with the account of the app, and writes its signed folder into a
folder, such as one that your friends import, in place of an older copy.

| Flag      | Does                                                                                          |
| --------- | --------------------------------------------------------------------------------------------- |
| `--store` | In place of a folder, uploads each file and `proof.jsonl` that the Store's Blossom server lacks, posts the release to the Store's relay, and prints its event id. |

- A release to the Store is proposed until an admin approves it; see
  [Publish to the Store](../further/share.md#publish-to-the-store).
- Its own folder keeps only the id that Share writes.

### store list

`openspot store list [--json]`

Prints each spot of the store and its `step=`: `get`, or `added` once you have it. `--json` prints JSON.

- `copy=` marks a spot whose update waits for `--yes` (`update`) and one you edited (`edited`).
- First it updates each spot that `store get` installed and you didn't edit, when its store has a newer version that
  asks for nothing new.

### store get

`openspot store get <id> [--yes] [--replace] [--keep-both]`

Installs a spot of a store: copies its folder into your spots folder, where search finds it, and leaves it off the
panel.

| Flag          | Does                                                                                 |
| ------------- | ------------------------------------------------------------------------------------ |
| `--yes`       | Installs a spot that the review would warn of. Without it, it prints the review.     |
| `--replace`   | When your spots have its id, moves yours to the Trash first.                         |
| `--keep-both` | When your spots have its id, installs it under a new id, such as `ports-2`, and its own `openspot spot run ports` runs the copy. |

- A spot of the Store comes from its relay's approved release. Openspot fetches each of its files by its sha256, reuses
  the ones this Mac has, checks each hash and the proof, and records `store:<relay>#<event id>` in `spots.lock`.

### store update

`openspot store update [<id>] [--yes]`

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
- A spot you edited takes no update.

### store revert

`openspot store revert <id> [--yes]`

Moves a spot you edited to the Trash and installs the version of its store in its place. Its data stays.

| Flag    | Does                                                                          |
| ------- | ----------------------------------------------------------------------------- |
| `--yes` | Takes a version that asks for a new use, binding or power. Without it, it prints only what the version adds. |

### store add

`openspot store add <folder or link>`

Adds nothing, since the relay store is Openspot's only store. It fails and says to import the spots of the folder or
the GitHub link with `openspot store open --file <folder or link>`.

### store open

`openspot store open [<id> | <event>] [--search <query>] [--file <folder or link>]`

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

### store proposed

`openspot store proposed [--json]`

Prints each proposed release of the Store, one that no admin approved or rejected yet, with its event id, spot, title,
version and author.

| Flag     | Does                                                                         |
| -------- | ---------------------------------------------------------------------------- |
| `--json` | Prints JSON, each release with `created`, the time it was proposed in seconds since 1970. |

- Your account signs in to the Store's relay, with no Touch ID, since only an admin sees a proposed release. A key that
  isn't an admin's sees only its own releases.

### store releases

`openspot store releases [--json]`

Prints the newest release of each of your spots: its `spot`, `title`, `version`, `state` and `event`. `--json` prints
JSON.

- `state` is `waiting`, `approved` or `rejected`. A rejection adds `reason`, the admin's words.
- It needs no Touch ID.

### store approve

`openspot store approve <event>`

Approves a release by the event id that `store proposed` prints, signed by your account after Touch ID, so the Store
lists it.

- Only an admin of the Store can. For any other key, it prints the relay's refusal.
- An approval after a rejection lists the release again, since the newest label of a release decides.

### store reject

`openspot store reject <event> <reason>`

Rejects a release by its event id, signed by your account after Touch ID, so the Store doesn't list it. Its author
reads the reason.

- Only an admin of the Store can. For any other key, it prints the relay's refusal.
- A rejection after an approval takes the release off the Store.
