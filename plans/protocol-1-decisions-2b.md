# Protocol 1: choices of phase 2, second half (the talk)

Each entry: the choice, and why.

## Search

- `[on] search` takes only `true`. A regex refuses the spot with "search takes true, and your spot decides which
  queries it answers." Why: a hard switch, as the doc says the spot decides.
- `answers` is gone and is an unknown key. Its two values moved:
  - `"last"`: an answer of a spot that sits after `*` in the search order (Settings › Search) shows under the found
    rows. `app/defaults.toml` lists Timeline in search, New spot and Store after Openspot's Settings, so a new Mac keeps
    today's order, and the person can drag them. A person whose config already holds a search order without them gets
    their answers above the found rows until they move them. Why: the plan gives the choice to the person, kept in the
    config, and the search order is the person's existing switch for where a spot's rows go.
  - `"card"`: an answer frame with one value, or one that its root's `value=` names, shows as one card, as the
    Calculator's does. Why: the frame already says it; no key of the manifest is needed.
- A spot that isn't JavaScript and doesn't stay is asked 100 ms after the last key (`SpotRun.answerPause`), with the
  newest query; a newer key cancels the wait and stops the run before it. JS and staying spots are asked at each key.
- The spots that had a regex now decide in their own code: the Calculator keeps the same pattern in `calculator.js`,
  Wishes answers only `http://` and `https://` links, Agenda only a query that holds `/remind`. New spot, Store and
  Timeline in search already printed nothing for an empty query.
- While a process spot has not answered the newest query, its answer to the query before stays on the panel, as the
  rule "the last answer stays until the newest text is answered" already said. With the pause it shows about 100 ms
  longer.
- `scripts/search-bench.sh` links every file of `app/Shared/` and reads each list with `show`, since it built nothing
  and read no apps or settings before. Both trees ran it on the same data (spots 9, apps 134, settings 53, emoji and
  symbols 5096). Main search p50 0.019 ms at 9b2d2776e and 0.018 ms here, p90 0.031 and 0.030 ms.

## Reactions

- A Mac event reaches a spot only while it shows, or when it keeps the timeline. `openspot.access.change` lost its
  pass to every spot, so it now follows that rule. `openspot.app.update` keeps the pass, and `openspot.app.launch` and
  `openspot.spot.install` reach each spot as before. During a grant the panel hides while System Settings is in
  front, so only a spot that keeps the timeline hears the change then; the others learn it at their next show. The
  test that a shown spot hears it during a grant is gone, since it cannot happen.
- An event that a spot emits carries its sender's chain and whether a person started it. A reaction runs as a
  pressed call when the person pressed the sender, so it may run a bound action that answers with a view. A reaction
  to an event that no person started still exits 2 on such an action.
- `openspot spot open` and `openspot spot choose` open a sheet only in a call that a person started or that an
  install opens; otherwise they exit 1 with "<spot> opens a sheet only in a run that a person started. Send a notification
  instead." Why: the rule "opens a sheet or form only when a person's act started its chain" needs a gate where the
  sheet opens.

## Views that send

- A view whose source holds `spot.send(` makes its block's value a word the spot must declare in `[actions.<word>]`.
  `openspot check` says "the <view> <part> runs <word>, which <spot> does not declare". Icon declares `drawer` and Usage
  `chart`. Why: only a view that sends runs its word; a view that only draws needs none.
- A pushed view that asks the person ends its call by its send; the action's run on the send answers `out=`, and the
  caller gets it, as a press in a list does (`BoundViewTests`).

## Drops

- When more than one action of a card takes the dropped files, the drop selects the card and opens its ⌘K menu with
  only those actions, and the files as the menu's head. Return runs the chosen one with the files. One match runs at
  once, as before. A drop on a float keeps the first match, since a float has no ⌘K menu of its card.

## Runs that wait on the person

- A staying act that a person started has no limit once the spot begins its answer (`call=<id>` of the act). A second
  press or a quit still ends it. Pen's overlay and Dictate's dictation and model download are such acts, so the 60 s
  limit no longer ends them. This replaces the phase 2a choice about Pen and Dictate. Cost: a staying spot that begins
  its answer and then hangs runs until the second press. An act that a person did not start, and one that never
  begins, keeps the limit.

## Docs

- Power in docs/react/mac-events.md runs again. Cups in docs/further/views.md stays `text`: it needs `role=` and the
  class names of phase 4. The pictures of docs/connect/other-spots.md stay `text`, since they are several spots.

## Left

- The new tests of the drop menu, the send view and the staying act were written before the code but first ran after
  it, so their failing run is not seen.
