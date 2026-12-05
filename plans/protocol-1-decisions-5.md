## Phase 5 — Programs and the manifest

- A `spot.toml` that names no `main` refuses its folder, with a fault that names the line to add, such as
  `main = "cups.sh"`. A draft (`state = "draft"`) that names no `main` yet is no fault, so New spot's build shows
  nothing while the agent writes the spot. Why: `main` is required, and a draft is a spot the agent is still making.
- `[scripts.<name>]` of Openspot's own spots keeps its default by name. Why: it is the app's own word, and the plan
  requires `main` of a spot.
- A keep-both install no longer renames the files named like the folder, and the revision hash of a spot no longer
  hides the folder's name in them. Why: `main` names the program, so a renamed file would leave `main` pointing at
  nothing. A spot's revision hash changes once for each spot, so a copy installed before may show as changed once.
