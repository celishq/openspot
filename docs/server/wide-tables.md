---
draft: true
---

# Change many rows at once

All of this works in the browser and in the Mac app. On the Mac, the table shows in a float: press `⌘K` and choose Open in Float. The panel is too narrow for one, so it shows the plain list.

## Select rows

`select: "many"` on a list puts a circle before each row, and Return selects the row. `⇧↓` selects more, `⌘A` selects all, and Esc clears. A right click on a row outside the selection acts on that row alone.

```js norun
{ box: "adsets", role: "list", select: "many", pin: "action", "column.name": "Name", "column.cpm": "CPM", "column.action": "Action" }
```

An action runs once for all of them. `input["openspot.items"]` is the list of their ids, also when it holds only one.

## Show every column

A table never hides a column. When the columns don't fit, it scrolls sideways. The first column always stays on the left. To keep one more in sight, name it in `pin`: it moves to the right end and stays there. `pin` takes one column.

A sheet is as wide as its table needs, in steps. To choose the width yourself, and keep it as more rows load, give the `frame` a `width`:

```js norun
{ frame: "Marketing", width: "full" }
```

| `width`     | How wide the sheet is                                                                       |
| ----------- | ------------------------------------------------------------------------------------------- |
| None        | In the browser, 6 for a page or a form. For a table, the first of 12, 16 and the whole window that it fits. |
| `4` to `16` | That many cells, each as wide as a small card.                                              |
| `"full"`    | The whole window.                                                                           |

A page or a form takes a `width` too. In a smaller window, the sheet is as wide as the window. On the Mac, `width` is how wide the float opens. Once a person resizes it, their size stays.

A cell with several lines takes a list, such as one value for each day:

```js norun
{ item: "1", parent: "adsets", title: "Broad", "data.name": ["Broad", "Desks"], "data.cpm": ["$6.64", "$12.09"] }
```

## Filter the rows

Print a menu over the list, and keep what each person picks. `env.caller.name` says who it is:

```js norun
{ field: "status", type: "choice", class: "self-start", value: status },
{ option: "all", parent: "status", title: "Any Status" },
{ option: "paused", parent: "status", title: "Paused" },
```

```toml
[actions.status]
close = false
```

Each pick runs `status` with the option as `input["openspot.value"]`, and then `show` again, which prints the rows that fit.

## Take a number in the menu

When an action has one number among its inputs, a person can type it in the `⌘K` menu, such as `bid 75`. `code` gives the action a short name, so `BC=75` works too:

```toml
[actions.bid-cap]
code = "BC"
inputs.value = { type = "number", required = true }
```

To run several actions at once, type their codes with a space between them, such as `BC=75 B=500`. They run in turn, each once the one before is done, and the rest don't run when one fails or its form is closed.

When people pick the action without a number, the menu asks for it in the place of its search. When the number isn't `required`, they can press Return with the field empty, and your action runs with none. An action with more inputs opens the form that it prints.

A number can be negative, and a comma counts as a decimal point, so `0,23` is `0.23`.

A code is letters. When a press outside the menu can run the action too, leave out `required` and print a form for the number, since that press brings none. Two actions can share a code when a `pattern` of their numbers tells them apart; else the build fails.

## Find a typo

A value that `select`, `pin` or `width` doesn't know changes nothing on the sheet. The browser's console names it, such as `marketing.spot: select takes many, and got all.` On the Mac, `openspot check sheet` does.
