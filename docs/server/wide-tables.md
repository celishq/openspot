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

A table in the browser never hides a column. When the columns don't fit, it scrolls sideways. The first column stays on the left, and the one that `fixed` names stays on the right.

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
