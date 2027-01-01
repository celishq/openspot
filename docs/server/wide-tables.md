---
draft: true
---

# Change many rows at once

These keys work in the browser. The Mac app doesn't know them yet, and shows the list as before.

## Select rows

`select: "many"` on a list puts a circle before each row, and Return selects the row. `⇧↓` selects more, `⌘A` selects all, and Esc clears. A right click on a row outside the selection acts on that row alone.

```js norun
{ box: "adsets", role: "list", select: "many", fixed: "action", "column.name": "Name", "column.cpm": "CPM", "column.action": "Action" }
```

An action runs once for all of them. `input["openspot.item"]` is then a list of ids, and one id when only one row is meant.

## Show every column

A table in the browser never hides a column. When the columns don't fit, it scrolls sideways. The first column always stays on the left. To keep one more in sight, name it in `fixed`: it moves to the right end and stays there. `fixed` takes one column.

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

When the action of a button has one number among its inputs, a person can type it in the `⌘K` menu, such as `bid 75`. `code` gives it a short name, so `BC=75` works too:

```js norun
{ button: "bid-cap", title: "Bid Cap…", code: "BC", scope: "item" }
```

Print a form when the number is missing. Two buttons can share a code when a `pattern` of their inputs tells the numbers apart.

## Find a typo

A value that `select`, `fixed` or `width` doesn't know changes nothing on the sheet. The browser's console names it, such as `marketing.spot: select takes many, and got all.`
