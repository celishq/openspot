# Spot stats

`openspot spot stats` prints what each spot cost and used:

```sh
openspot spot stats --days 7
```

It prints an `item=<id>` block for each spot, the most CPU first, then a `use=<n>` block for each call refused because
the spot doesn't list its use, the newest first, then a `search=<text>` block for each search that found nothing.

| Flag            | Does                                                                                                                         |
| --------------- | ---------------------------------------------------------------------------------------------------------------------------- |
| `--days`        | Adds up the last days. Openspot keeps 90, and today's numbers are live.                                                      |
| `--spot`        | Shows one spot.                                                                                                              |
| `--by version`  | Prints a row for each version of a spot, the oldest first, so you can compare a spot before and after a change.              |
| `--json`        | Prints the days as JSON.                                                                                                     |
| `--openmetrics` | Prints each counter as [OpenMetrics](https://openmetrics.io) text, labelled by `spot`, and by `version` with `--by version`. |

A version is a short hash that changes each time a file of the spot is written, replaced or touched. The version `-`
holds the counts with no known version, and sorts first.

An act is something people did with a spot: they opened its sheet, picked an item, pressed, set or toggled something, or
ran one of its actions. Acts on one spot within 2 seconds count as one, and a read, such as a show, is none.

| Item key                       | Holds                                                                                                                                 |
| ------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------- |
| `title`, `detail`              | The name of the spot, and its numbers in words.                                                                                       |
| `version`, `since`             | With `--by version`, the version of the item, and when it was first counted.                                                          |
| `runs`, `failures`             | The calls that ended, and those that failed.                                                                                          |
| `cpu`, `seconds`               | The CPU seconds of its processes, and the wall time of its calls.                                                                     |
| `read`, `written`              | The bytes its processes read and wrote.                                                                                               |
| `wakeups`                      | The times its processes woke the CPU.                                                                                                 |
| `acts`, `last`                 | The acts, and the time of the last one.                                                                                               |
| `days`                         | The acts of each day, oldest first. `-` for a day with no count.                                                                      |
| `reads.<reason>`               | The shows for one reason, such as `reads.sheet.open=3` or `reads.clock=40`.                                                           |
| `hidden.cpu`, `hidden.wakeups` | The part of `cpu` and `wakeups` spent while the panel was hidden.                                                                     |
| `p50`, `p95`                   | The seconds within which half, and 95 in 100, of its shows and searches first answered.                                               |
| `memory`                       | The most memory its own process held at once, in bytes, not counting the processes it starts.                                         |
| `seen`                         | The days that hold a count of the spot.                                                                                               |
| `runs.by.<id>`                 | The part of `runs` that the spot `<id>` started with `openspot spot run`.                                                             |
| `ran.<id>`                     | The runs of the spot `<id>` that this spot started with `openspot spot run`.                                                          |
| `failures.<kind>`              | The failures of one kind: `timeout`, `exit` or `output`.                                                                              |
| `failed`                       | The time of its last failure.                                                                                                         |
| `call.<noun>.<verb>`           | The count of one call that needs a use, such as `call.screen.shot=2`.                                                                 |
| `network`                      | `declared` when its `spot.toml` names `network`.                                                                                      |
| `bodies`, `body`               | The runs of the `body` of its `SpotView`, and their seconds in all, less the bodies of the views inside it, which SwiftUI runs later. |
| `fault`, `color`               | Its last error, with `color=bad`.                                                                                                     |

- A `use` block holds `time`, `spot`, `call`, such as `app.quit`, and `declared`, which is `false`. A day keeps 100.
- A `search` block holds the words in lower case, and their `count`. A search of 3 letters or more counts when you clear
  it or hide the panel with no pick, by the longest text that found nothing. A day keeps 50.
