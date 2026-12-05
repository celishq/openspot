## Phase 5 — Programs and the manifest

- A `spot.toml` that names no `main` refuses its folder, with a fault that names the line to add, such as
  `main = "cups.sh"`. A draft (`state = "draft"`) that names no `main` yet is no fault, so New spot's build shows
  nothing while the agent writes the spot. Why: `main` is required, and a draft is a spot the agent is still making.
- `[scripts.<name>]` of Openspot's own spots keeps its default by name. Why: it is the app's own word, and the plan
  requires `main` of a spot.
- A keep-both install no longer renames the files named like the folder, and the revision hash of a spot no longer
  hides the folder's name in them. Why: `main` names the program, so a renamed file would leave `main` pointing at
  nothing. A spot's revision hash changes once for each spot, so a copy installed before may show as changed once.

## [uses] is a table of reasons

- `uses` takes a table: a `[uses]` section, an inline table or dotted keys, at the top and in an action. A list refuses the
  spot with a line that shows the table form, so an old spot says what to change. An empty reason counts as none.
- `[descriptions]` is now an unknown table: skipped, logged and named by `openspot check`, like any other.
- I wrote the reason of each use of every shipped spot, example and core spot by hand. Their words are mine; check them.
- An action's `detail` is the second line of its row in search, in place of the spot's title, and `description` in
  `openspot spot actions`.
- The use `read` is now `context`, with no alias.

## files

- `files = [...]` replaces `writes` and the use `files`, with no alias. The use `files` is now an unknown use, which
  refuses the spot. The setting is `files`, which `[settings]` may not take.
- `"~"` alone stays `~`, unexpanded, and means no write fence; any other `~/…` expands to the home folder.
- Draw had the use `files` and `stay = true`, and the doc says a spot with `files` doesn't take `stay`. Draw only wrote
  outside its data folder to move a deleted board to the Trash, so it now calls `openspot file remove` and has no
  `files`. A deleted board keeps its own file name in the Trash in place of `<title>-<time>`.
- Wishes keeps its list in any folder people pick, so it has `files = ["~"]`.
- `AppPlaces.test` takes a trash, so DrawSpotTests trashes into its own home and never into the person's Trash.

## The id key

- A spot's id is `id` of its spot.toml, else its folder's name. Config, the data folder and bindings already key by
  the spot's id, so they follow `id` with no move; a folder renamed after `id` is written keeps them.
- A share writes `id = "<the folder's name>"` in place of a random id, so the first share changes no id and loses no
  config. A spot stays its account and its id together, so two accounts may share a name.
- A second own folder with the same id is refused: "<folder>.spot has the id <id> of another spot. Give it an id of its
  own in its spot.toml."
- Keep-both rewrites the copy's top-level `id` line to its new folder's name, so the copy loads beside the first.

## The cut keys

- `pages`, `query`, `fetch-limit` and `share` are gone with no alias: each is now an unknown key, skipped and named by
  `openspot check`. Any route opens, so the toast "takes no page" and the check of a pushed page go. A fetch reads
  32 MB at most for every spot. A share sends every file but hidden ones and `tests/`.
- The spot vector of `SpotProofVectorTests` keeps its `share = [...]` line: its bytes are signed, and no manifest reads
  them.

## Programs

- Openspot builds no program: `SwiftProgram`, its cache under `Library/Caches/<bundle>/swift`, its prune and the
  "Building…" state of a sheet go. Forget no longer lists the old cache, which the Mac clears as any cache.
- A Swift spot is `main.swift` plus `sources/`, so its `build` names its files by a glob. Draw keeps `model/` and `app/`.
- Its `build` runs `swiftc -O -target <cpu>-apple-macos26.0` for arm64 and x86_64 and joins them with `lipo`, so the
  line needs nothing but the Command Line Tools.
- `SpotBuild` (Core) is due when the program is missing or a file of the folder, hidden files and `tests/` aside, is
  newer than it. A failed build reads "The build of <id> failed: <its last stderr line>", and `openspot check` names it
  as a fault of the spot.
- `scripts/spot-build.sh` holds the same rule for the app's build and `make store`/`make examples`: the app's build runs
  it before it copies `core/` and `store/`, also in Debug, and a Release build signs each program with `-o runtime`.
- A review asks for the Command Line Tools only for views that a spot has not built.

## Shared programs

- A share, from the panel or `spot publish`, first runs the spot's `build` when it is due, and always when the spot is
  a fork: its installed proof names another account than the one that signs.
- A share and `openspot check` read the head of `main`. A Mach-O program with no `build` fails both: "<Name> holds the
  program <main> and no build that makes it from its source. Name the command that builds it in build of its
  spot.toml." A Mach-O program without both arm64 and x86_64 fails a share: "The program <main> of <Name> runs only on
  Macs with Apple chips. Build it for arm64 and x86_64, and join the two with lipo." A script `main` is never checked.
- Each add of a spot (`spot add`, `store get`, Install, a `.spot` file) clears `com.apple.quarantine` from each
  executable file it puts in place.
- The stay framing in the code already is the one of `docs/reference/protocol.md`; nothing changed.
