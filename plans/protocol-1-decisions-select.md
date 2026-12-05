# Phase 4 — Selectable blocks: decisions

- `BlockKind.isSelectable(_:)` and `selectableKey` sit in `BlockKind+Selectable.swift`, with the same signature and
  meaning as on `protocol-1-keys`, which defines them in `BlockKind+Faults.swift`. At the merge keep one copy: delete
  this file and keep `pressKeys` (`action`, `wait`), or use the keys branch's `selectedKeys`. Here, `selectable` joins
  `commonKeys`, and a selectable block also takes `action`, `wait` and `data.*` with no fault.
- A selected field keeps its own act on Return: a switch flips, a menu opens. The spec's "any other kind runs `press`"
  holds for a text, a number and a picture; a field's action is its change.
- A selectable block other than a field closes the panel after its press, as an item does; `close=false` keeps it open.
  A field keeps staying open, so a selectable switch does not close the panel when it flips.
- A placed block with `selectable=true` stands for its row through `Frame.picks`, a `SpotItem` of the block, so its
  peek, its ⌘K menu and its press reuse what a row has. Return on it runs `press` with its id through the same pick as
  a row, so `action=route push …` works there too.
- A box with `selectable=true` is not selectable yet: a box has no part and no row. A peek whose parent is a box stays
  unread.
- A row that can't be selected is never selected by the arrows, the pointer, select-first or a ⌘ number; a click on
  it runs nothing.
- The search still ranks a row that can't be selected, so a heading row that matches the query shows.
- A group's heading is a `text` child of the list right before the group's box. It draws as today's group title (the
  section line over the group) and is no row; a group box's `title` is no longer read. A text in a list that heads no
  group is a row that can't be selected, drawn with no fill and no button.
- An item takes a child `field type=bool` as its switch and a child `number` (any variant) as its number, grouped into
  the item as an option is into its field. Return or a click on the item flips the switch: it runs the field's id with
  `input.openspot.value`, as a switch row did, with the item's `data.*`. The child's own `action=` is not read.
- Two spots move here: Timeline (`core/openspot.spot/timeline.js`) and Caffeinate's process page print each group's heading as a `text` before its box, since their
  tests read the sections. At the merge, keep the other branch's caffeinate.sh if it moved the same lines. System,
  usage, wishes and Caffeinate's switch rows move in another branch. Until they do, System and Usage lose their group titles here, and a number or field row of a list
  (System's devices, Usage's series, Caffeinate's switches) can't be selected, since only an item is by default.
- A `field type=shortcut` row records only with `selectable=true` now; the fixture of `PanelKeysTests` says so. No
  shipped spot prints such a row in a list.
