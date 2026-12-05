## Phase 3 — Notify and dry-run

- Only the words a spot uses move: the `notify` command, its help, `env.notify` and the `["notify", …]` arrays. The app's
  own types keep their names (`Toast`, `ToastNote`, `ToastCall`, `ToastPanel`, `make toast-demo`). Why: they are not
  protocol, and renaming some thirty types would widen the merge with phases 2 and 4.
- The head of the frame on stdin is `frame=` with `title`, `detail`, `icon` and `class`, as commands.md lists. `--id` and
  `--action` come only from flags. A stdin with no `frame=` head draws its blocks with no head. A first block of `out=`,
  `form=` or `error=` fails, and so does an unknown key of the head.
- `notify` with words reads no stdin; with no words it reads stdin, and nothing to show fails. Why: "With no words, it
  draws the frame on stdin."
- A notification's frame takes Openspot's blocks and the views of the spot that sends it. Sent from outside a spot, it
  takes only Openspot's blocks.
- `env.notify(blocks, { id, … })` writes the array as a handler's array answer, so a head is a `{ frame: "", … }`
  block that the author writes. It takes the same options as words.
- The `toast:` class prefix stays until phase 4 renames it to `notification:`. The examples that need `notification:` or
  `variant=ring` stay in `text` fences.
- `openspot spot run <spot> <action> --dry-run` refuses, with exit 2, an action with no `dry-run = true`. Why: a read of
  an action that doesn't expect one would act with its writes refused, half done.
- One rule in `SpotRun.send` turns each run of a `dry-run = true` action that a person starts into a read first: a
  global key, Return on a spot's one action, a `⌘K` row, a button of a sheet, a float or a window, and a search row.
  The read is the action's word with `input.openspot.dry-run=true`, the 10 s limit of `show`, and no `show` over it while
  it is up. It answers in the spot's sheet, or in its float or window, and opens the sheet also for a spot with no sheet
  of its own, which else opens its Settings. The hint shows `⏎ <action title>`, and Return, in the panel or the float,
  runs the action. Why: an entry point added later goes through `send` too, so none can skip the read.
- A call from another spot or an agent (`openspot spot call`, a binding, `SpotRun.call`) is not previewed. Why: no
  person is there to read it, and `spot run --dry-run` asks for the read explicitly.
- A search row that launches a `dry-run` action answers `stopped`, since its act ends at the read, not at the run.
- A command that changes the Mac, refused in a dry-run, says the refusal of any read ("cannot run in a show").
- The dry-run example of Water in docs/act/actions.md stays in `text` fences: its toml and script are fragments of
  Water, whose spot.toml stays text for a key of phase 2.
