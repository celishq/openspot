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
