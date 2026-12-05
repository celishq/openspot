# Phase 4: each kind owns its keys

- A `text` with `title` takes `value`. Its `detail` becomes a second `text` with `class=font-detail text-secondary`, or
  `class=font-detail` with the old `color` when it had one, since a text with a detail drew the colour on its detail.
  Where the old text sat in a row (`flex-row`), the two texts sit in a `box` in its place, so they still stack. Reason: the
  decided form. `text-secondary` keeps the faint look of the old detail line.
- A group heading is a `text class=font-section` child of the list box, right before its group box (System, Usage,
  Wishes). Core does not read it yet. The select phase builds how a list draws a text child.
- A `number` takes `detail` (blocks.md, Numbers). Reason: a big ring draws its detail inside the ring, under the value,
  and no box of blocks can place a text there. The coordinator chose this.
- A `button` takes `placeholder` (blocks.md, Buttons): with it, the button is a command that takes typed text, such as
  Caffeinate's "Keep awake for…". The coordinator chose to keep the feature.
- A non-item row in a list becomes an `item` (title, detail, icon, pin) with its control as a child `parent=<item>`:
  Caffeinate's switch rows hold a `field type=bool`, System's device rows a `number variant=ring`, and Usage's rows a
  `number variant=series`. Caffeinate's rows take the ids `display-row` and `lid-row`, so the switches keep `display` and
  `lid`, the actions they run. The select phase builds how an item draws such a child. Until then these rows draw as
  plain items, and `openspot check` reports "the block sits inside the item".
- A row's own keys move to `data.*`: Usage's `acts`, `cpu` and `state` (its chart reads `data.*`) and Agenda's `meeting`
  and `done` in its sample (its script already printed `data.*`).
- Agenda's coloured mark of an event is a `picture` with the colour as its `value`, since a box takes no `color`. A
  reminder's tick takes no `color`, so its colour is gone: a field has no colour key.
- System's battery and devices gauges drop `icon`: a number has none, and the sheet and the card never drew it.
- New's Agent and App choices drop the field's `icon` (sparkles, macwindow). A field has none, and a `picture` beside
  each choice in a row failed the fit check of its cell and changed the form's parts. The symbols showed no fact the
  title doesn't.
- Share setup's problem and found lines drop the text's `icon` for a `picture` beside the text in a row.
- The fault "the part has an unknown key combination" for a non-button goes, since only a button takes `shortcut` and
  an unknown key already reports it.
- `docs/remember/timeline.md`: the output of `openspot timeline list` is lines a spot reads, not a frame, so its fence
  is `text`. Its keys `spot`, `at`, `kind` and `key` stay.
- `scripts/pixel-diff.sh` drops the `detail` of its Focus switch, since a field has none, and its button's old
  `look=strong` becomes `class=bg-accent`. Its pictures change once.
- A `field type=shortcut` takes `shake` (the person's choice). The code and spots that use it come back on protocol-1.
- A text's words are its `value`. `SpotPart` reads `value` for a text when it has no `title`, and so does a
  menu bar metric (`MetricValue`), so tests, the renderer and System's menu bar read the moved spots.
- Not done: the load still draws a key that its kind doesn't take, such as a text's `title`, though SPOTS.md says
  Openspot skips it. About 148 test fixtures in 41 files still print a `text` with `title`. They pass, since the renderer
  still reads it.
- Red on this branch until the merge with protocol-1-select, which builds a list's text child and an item's control
  child: `SampleSpotsTests.testTheCheckFindsNoFaultInTheSpotsAndTheExamples` (System's group headings and Caffeinate's
  switches), `CaffeinateSpotTests.testItOffersItsDurationsAsASheetOfRowsAlone`,
  `CaffeinateSpotTests.testAPickOfTheLidRowTurnsItOnAndKeepsItAsASetting`, and the two `WishesSpotTests` of groups.
  `NewSpotTests.testTheGuideAndThePartsTakeTheSameKeys` reads a `## Kinds of block` section that the docs no longer
  have; it belongs to the docs work of phase 4.
