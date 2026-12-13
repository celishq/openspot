# Other spots and the Store

These commands call other spots, and add, share and review spots, and use the Store:

```sh
openspot run picker.pick --out until
openspot spot list
openspot store update
```

| Command | What it does |
| --- | --- |
| [`run`](#run) | Runs an action of a spot you bind. |
| [`pipe in`](#pipe-in) | Prints the bytes of the pipe input. |
| [`pipe out`](#pipe-out) | Sends stdin as the pipe output. |
| [`emit`](#emit) | Sends one of your spot's events. |
| [`spot list`](#spot-list) | Lists each spot that the app loads. |
| [`spot add`](#spot-add) | Adds a spot to your spots folder. |
| [`spot allow`](#spot-allow) | Lets an added spot make one more use. |
| [`spot remove`](#spot-remove) | Moves an added spot to the Trash. |
| [`spot delete`](#spot-delete) | Moves a spot's folder to the Trash. |
| [`spot stop`](#spot-stop) | Ends a spot's program in the background. |
| [`spot edit`](#spot-edit) | Opens the Edit sheet of a spot. |
| [`spot prompt`](#spot-prompt) | Copies a prompt that changes a spot. |
| [`spot share`](#spot-share) | Shares a spot. |
| [`spot choose`](#spot-choose) | Drops chosen files on a spot. |
| [`spot review`](#spot-review) | Shows the whole text of a spot. |
| [`spot verify`](#spot-verify) | Checks the proof of a spot. |
| [`spot publish`](#spot-publish) | Signs a spot and writes or uploads it. |
| [`store list`](#store-list) | Lists each spot of the store. |
| [`store get`](#store-get) | Installs a spot of a store. |
| [`store update`](#store-update) | Updates the spots that store get installed. |
| [`store revert`](#store-revert) | Puts the store's version in place of yours. |
| [`store add`](#store-add) | Fails: the relay is the only store. |
| [`store open`](#store-open) | Opens the Store tab of the Hub. |
| [`store proposed`](#store-proposed) | Lists the proposed releases of the Store. |
| [`store releases`](#store-releases) | Lists the newest release of each spot. |
| [`store approve`](#store-approve) | Approves a proposed release. |
| [`store reject`](#store-reject) | Rejects a proposed release. |

## Talk to another spot

`run` and `emit` need the other spot in your `[bindings]`; see [Talk to other spots](../connect/other-spots.md).
`pipe in` and `pipe out` run in the action that `run` calls, or that people run on an attachment or a drop.

### run

`openspot run <binding>.<action> [<name>=<value>...] [--out <name>] [--stdin <name>]`

Runs an action of a spot you bind, waits, and prints its [`out=` block](protocol.md#the-answer).

<details>
<summary>Details</summary>

- `--out <name>` prints only that output, one value a line.
- It works in a read, but the action it runs can't show a view there.
- When the action answers with a view, the view shows over your sheet. Until the run ends, each call of that view has
  your spot's id in `input.openspot.for`.
- When the action has a `pipe` input, your stdin goes to it. A required one needs stdin from a pipe or a file.
- When the action has a `pipe` output, its bytes go to your stdout in place of the `out=` block. `--out <name>`
  still prints that output after the bytes.
- [Pipe through another spot](../connect/other-spots.md#pipe-through-another-spot) shows both at work.

</details>

### pipe in

`openspot pipe in`

Prints the bytes of the action's [`pipe` input](spot-toml.md#inputsname), byte for byte. It runs only in an action
that `run`, an attachment or a drop called, and exits 2 in an action with no `pipe` input.

### pipe out

`openspot pipe out`

Sends its stdin, byte for byte, as the action's [`pipe` output](spot-toml.md#outputsname) to the stdout of `run`, or
to the clipboard after an attachment or a drop. It runs only in an action that `run`, an attachment or a drop called,
and exits 2 in an action with no `pipe` output. When the reader of that
stdout quits early, it exits 141, as a command that a broken pipe ends does.

### emit

`openspot emit <event> [<name>=<value>...]`

Sends one of your spot's [events](spot-toml.md#eventsname) and returns at once.

- [Tell other spots what happened](../connect/other-spots.md#tell-other-spots-what-happened) shows it at work.


## Spots and the Store

### spot list

`openspot spot list [--core] [--json]`

Prints an `item=<id>` record for each spot that the app loads.

<details>
<summary>Details</summary>

- Each has its `state=` (`ready`, `access` or `review`) and its `uses=`.
- `needs=` names each macOS permission it needs that is denied or not asked yet, and `refused=` the uses it was
  refused.
- `last.<use>=` is the time of its last call of each use. `access.<use>=` names the permissions that the calls of a use
  need, and `maybe.<use>=` those they may need.
- `--core` prints each spot that comes with Openspot, with `own=` when a spot of your spots folder takes its place.

</details>

### spot add

`openspot spot add [git url | folder | file.spot | link to one spot] [--yes] [--replace | --keep-both]`

Adds a spot to your spots folder and records it in `spots.lock`. Needs `spots`. Fails in a read.

<details>
<summary>Details</summary>

- A git spot comes at its newest commit. A source that `spots.lock` has already updates its spot.
- A link to one spot is an https address of a `.spot` file, or a GitHub link to a `.spot` folder, such as
  `https://github.com/owner/spots/tree/main/clock.spot`. Openspot fetches a link once and never checks it for an
  update. To take a newer version, add the link again.
- Openspot adds such a link only when someone signed it, and leaves it off the panel.
- When your spots have its id, `--replace` moves yours to the Trash first, and `--keep-both` adds it under a new id.
- With no source, it adds each spot of `spots.lock` that is missing, at its commit.
- An update that needs a new use also needs `--yes`.

</details>

### spot allow

`openspot spot allow <id> <use>`

Lets a spot that `spot add` added make the calls of a use that its `spot.toml` doesn't name, and records the use in
`spots.lock`, as an update with `--yes` does. Only you can run it.

### spot remove

`openspot spot remove <id>`

Moves a spot that `spot add` or `store get` added to the Trash, and drops it from `spots.lock`. Its data stays. Needs
`spots`. Fails in a read.

### spot delete

`openspot spot delete <id>`

Moves a spot's folder to the Trash, as Remove in its ⌘K menu does. Its data stays. Needs `spots`. Fails in a read.

### spot stop

`openspot spot stop <id>`

Ends the program that a spot left running in the background, as Stop in its ⌘K menu does. Needs `spots`.

### spot edit

`openspot spot edit <id>`

Opens the Edit sheet of a spot, as Edit in its ⌘K menu does, or a file that doesn't load in the text editor. Needs
`spots`. Fails in a read.

### spot prompt

`openspot spot prompt <id>`

Copies a prompt that asks a coding agent to change a spot. Needs `spots`. Fails in a read.

- A spot that comes with Openspot refuses it, and `spot edit`, `spot delete`, `spot remove` and `prompt change` too.

### spot share

`openspot spot share <id>`

Shares a spot, as Share in its ⌘K menu does. Needs `spots`. Fails in a read.

### spot choose

`openspot spot choose <id>`

Asks for files, and drops the chosen ones on a spot that takes them, as a press of its card does. Fails in a read.

### spot review

`openspot spot review <id>`

Shows the whole text of a spot that comes with the app, and what of it runs by itself. Fails in a read.

- For a spot of a store, it opens its page in the Store, which shows the same review above its Install.

### spot verify

`openspot spot verify <file.spot | folder>`

Checks the proof of a spot: that each file is the one its last release signed, and that each release and account event
is signed and follows the one before.

- It prints who signed it, its version and what it was forked from, or the first fault.

### spot publish

`openspot spot publish <id | folder> [<folder>] [--store]`

Signs a spot, by its id or its folder, as Share does, with the account of the app, and writes its signed folder into a
folder, such as one that your friends import, in place of an older copy. Only you can run it.

- With `--store` in place of a folder, it uploads each file and `proof.jsonl` that the Store's Blossom server lacks,
  then posts the release to the Store's relay and prints its event id. The release is proposed until an admin approves
  it; see [Publish to the Store](../further/share.md#publish-to-the-store).
- Its own folder keeps only the id that Share writes.

### store list

`openspot store list [--json]`

Prints each spot of the store and its `step=`: `get`, or `added` once you have it. Needs `spots`.

- First it updates each spot that `store get` installed and you didn't edit, when its store has a newer version that
  asks for nothing new.
- `copy=` marks a spot whose update waits for `--yes` (`update`) and one you edited (`edited`).

### store get

`openspot store get <id> [--yes] [--replace] [--keep-both]`

Installs a spot of a store: copies its folder into your spots folder, where search finds it, and leaves it off the
panel. Needs `spots`. Fails in a read.

<details>
<summary>Details</summary>

- A spot that the review would warn of prints the review and installs only with `--yes`.
- A spot of the Store comes from its relay's approved release. Openspot fetches each of its files by its sha256, reuses
  the ones this Mac has, checks each hash and the proof, and records `store:<relay>#<event id>` in `spots.lock`.
- When your spots have its id, `--replace` moves yours to the Trash first, and `--keep-both` installs it under a new
  id, such as `ports-2`, and its own `openspot spot run ports` runs the copy.

</details>

### store update

`openspot store update [<id>] [--yes]`

To update a spot that `store get` installed, run `openspot store update <id>`. With no id, it updates each such spot.
`store list` shows `copy=update` on each spot with an update. Needs `spots`. Fails in a read.

<details>
<summary>Details</summary>

- When a newer version of a spot of the Store is approved, it's an update. It must come from the same account, and
  its proof must hold each release you have. A release by another account, a fork, or one not yet approved is no update.
  Openspot checks the relay first, fetches the new version's files, checks each hash, and records its `store:<relay>#<event id>`
  in `spots.lock`.
- When the relay, a file or the proof fails, the update stops, prints why, and keeps the version you have.
- Only a spot of the Store takes an update. A spot you imported from a folder or GitHub takes none, and Openspot reads
  the folder or asks GitHub nothing.
- An update that asks for a new use, binding or power prints only what it adds and needs `--yes`.
- A spot you edited takes no update.

</details>

### store revert

`openspot store revert <id> [--yes]`

Moves a spot you edited to the Trash and installs the version of its store in its place. Its data stays. Needs `spots`.
Fails in a read.

- A version that asks for a new use, binding or power prints only what it adds and needs `--yes`.

### store add

`openspot store add <folder or link>`

Adds nothing, since the relay store is Openspot's only store. It fails and says to import the spots of the folder or
the GitHub link with `openspot store open --file <folder or link>`.

### store open

`openspot store open [<id> | <event>] [--search <query>] [--file <folder or link>]`

Opens the Store tab of the Hub when given nothing. Fails in a read.

<details>
<summary>Details</summary>

- An id opens the page of a spot, and `--search` puts its words in the search.
- An event id that `store proposed` prints opens the page of that release. Openspot signs in to the relay with no Touch
  ID, fetches the release's files, checks its signatures, and prints the folder that holds them. The page offers Approve
  and Reject in place of Get, and installs nothing.
- `--file` opens the review of a folder of spots, of a spot folder, of a link to one spot, or of a link to a public
  GitHub repository or a folder in it, such as `https://github.com/celishq/openspot/tree/main/examples`. Openspot reads
  a folder or fetches a GitHub link once, and lists each spot folder in it, at any depth. Get installs a spot after its
  review. Openspot never reads the folder or checks the link for an update.

</details>

### store proposed

`openspot store proposed [--json]`

Prints each proposed release of the Store, one that no admin approved or rejected yet, with its event id, spot, title,
version and author. Your account signs in to the Store's relay, with no Touch ID, since only an admin sees a proposed
release. `--json` prints them as JSON, each with `created`, the time it was proposed in seconds since 1970.

- A key that isn't an admin's sees only its own releases.

### store releases

`openspot store releases [--json]`

Prints the newest release of each of your spots: its `spot`, `title`, `version`, `state` and `event`.

<details>
<summary>Details</summary>

- `state` is `waiting`, `approved` or `rejected`.
- A rejection adds `reason`, the admin's words.
- It needs no Touch ID.

</details>

### store approve

`openspot store approve <event>`

Approves a release by the event id that `store proposed` prints, signed by your account after Touch ID, so the Store
lists it. Only an admin of the Store can.

- An approval after a rejection lists the release again, since the newest label of a release decides.
- When your key isn't an admin's, it prints the relay's refusal.

### store reject

`openspot store reject <event> <reason>`

Rejects a release by its event id, signed by your account after Touch ID, so the Store doesn't list it. Its author
reads the reason. Only an admin of the Store can.

- A rejection after an approval takes the release off the Store.
- When your key isn't an admin's, it prints the relay's refusal.
