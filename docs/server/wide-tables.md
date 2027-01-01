---
draft: true
---

# Change many rows at once

The selection and the codes work in the browser and in the Mac app. The Mac app doesn't know `pin`, `width` and a cell with several lines yet, and shows such a list with the columns that fit.

## Select rows

`select: "many"` on a list puts a circle before each row, and Return selects the row. `⇧↓` selects more, `⌘A` selects all, and Esc clears. A right click on a row outside the selection acts on that row alone.

```js norun
{ box: "adsets", role: "list", select: "many", pin: "action", "column.name": "Name", "column.cpm": "CPM", "column.action": "Action" }
```

An action runs once for all of them. `input["openspot.items"]` is the list of their ids, also when it holds only one.

## Show every column

A table in the browser never hides a column. When the columns don't fit, it scrolls sideways. The first column always stays on the left. To keep one more in sight, name it in `pin`: it moves to the right end and stays there. `pin` takes one column.

A sheet is as wide as its table needs, in steps. To choose the width yourself, and keep it as more rows load, give the `frame` a `width`:

```js norun
{ frame: "Marketing", width: "full" }
```

| `width`     | How wide the sheet is                                                                       |
| ----------- | ------------------------------------------------------------------------------------------- |
| None        | 6 for a page or a form. For a table, the first of 12, 16 and the whole window that it fits. |
| `4` to `16` | That many cells, each as wide as a small card.                                              |
| `"full"`    | The whole window.                                                                           |

A page or a form takes a `width` too. In a smaller window, the sheet is as wide as the window.

A cell with several lines takes a list, such as one value for each day:

```js norun
{ item: "1", parent: "adsets", title: "Broad", "data.name": ["Broad", "Desks"], "data.cpm": ["$6.64", "$12.09"] }
```

## Take a number in the menu

When an action has one number among its inputs, a person can type it in the `⌘K` menu, such as `bid 75`. `code` gives the action a short name, so `BC=75` works too:

```toml
[actions.bid-cap]
code = "BC"
inputs.value = "number"
```

To run several actions at once, type their codes with a space between them, such as `BC=75 B=500`. They run in turn, each once the one before is done, and the rest don't run when one fails or its form is closed.

A code is letters. Print a form when the number is missing. Two actions can share a code when a `pattern` of their numbers tells them apart; else the build fails.

## Find a typo

A value that `select`, `pin` or `width` doesn't know changes nothing on the sheet. The browser's console names it, such as `marketing.spot: select takes many, and got all.`
