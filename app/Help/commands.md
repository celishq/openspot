# The openspot commands

`draft` · `openspot guide commands` prints this page. It holds the rules of every call of the `openspot` command, from
a spot or a terminal. `openspot help` lists every verb, grouped by what it's for.

```sh
openspot help clipboard
openspot emoji list
```

The first call prints the verbs of one noun, then its guide when it has one, such as `screen` or `calendar`. The second
prints each emoji as an item.

## How a call ends

A call ends with one of these exit codes:

| Exit code | Means                                                                                          |
| --------- | ---------------------------------------------------------------------------------------------- |
| `0`       | Done. An action's outputs are on stdout.                                                       |
| `1`       | Failed, such as an action that answered `error=`. The message is on stderr.                    |
| `2`       | `openspot` doesn't take its words: an unknown verb, binding or action, or an input of the wrong type. |
| `3`       | It needs the app, and no app answered.                                                         |
| `4`       | The person closed what it showed, such as the form of an action that `run` runs. It's not a failure. |

- Words that `openspot` doesn't take print the verbs of the noun they name, or the command they're closest to.
- `openspot help <noun>`, or `--help` after a noun or a verb, prints only its verbs. `openspot help --json` prints each
  verb with its form, its effect and whether it needs the app.
- A call that reads files or asks the Mac gives the same answer whether Openspot is running or not. A call that needs
  the running app starts it, and waits up to 10 seconds. Ctrl-C stops a call, and the stopped work changes nothing.
- `openspot --config <folder> <call>` reaches the Openspot that runs on that config folder. Within a spot, `openspot`
  reaches the app that ran the spot.
- In each command, an app is its bundle ID, such as `com.apple.Safari`.
- A capability that can't answer prints `status=<word>`, as
  [`translate text`](../../docs/reference/commands-mac.md#translate-text) does.
- Each call that lists or reports, such as `app status`, `power readings`, `account show`, `spot list`, `spot stats`,
  `store list`, `setting list` and `theme list`, prints blocks, the format of a frame. `--json` prints JSON.
- Commands only grow; see [Versions](../../docs/reference/protocol.md#versions).

## The commands that fail in a read

A read, such as `show`, `search`, `every` or an event's handler, changes nothing and opens nothing. So a call fails in
it when it waits for the person, captures the screen, changes the Mac, the person's data or Openspot, moves the flow of
sheets, or opens a window or the panel. [The openspot command](../../docs/reference/commands.md) marks each such call
"Fails in a read".

## Commands

[The openspot command](../../docs/reference/commands.md) lists each command, one entry each, with its flags.
[Build and check a spot](../../docs/build-and-check-a-spot.md) shows how the commands that try a spot work together.
