# The protocol on macOS

[The protocol](protocol.md) holds the rules that are the same on every system. This reference says how Openspot keeps
them on macOS. It isn't frozen, and may change in any version.

## A run and its processes

Openspot starts your program in a process group of its own. Each program that your program starts joins that group,
unless it makes a group of its own, as one that Foundation's `Process` starts does. Either way, it belongs to the run.

- Openspot takes the id of the process that sent a command from the socket, which the system gives it. It walks from
  that process to its parent, and on, until it reaches your program. Each parent must have started before its child,
  so a process id that the system gives again to a new process never matches.
- A command whose walk reaches no run of a spot comes from the person, as one from Terminal does.
- The `openspot` command walks its own parents the same way, to the Openspot app that started the run, and reaches that
  app. So a run of a Debug build and a run of a release never reach each other's app. Outside any run, it reaches the app
  of its own folder.
- A stop sends `SIGTERM` to the group and to each program that descends from the run, in a group of its own too, and
  `SIGKILL` 2 seconds later. When Openspot crashes, a helper of its own sends them, so a run never outlives Openspot.
- When your program exits, Openspot stops what's left of its run: its group, and each program of another group that
  sent a command as your spot.
- A program that your program starts as its child is part of the run: it has your spot's rights, and it stops at the
  run's end. To start something that outlives the run and acts as the person, such as a Terminal window with an agent
  in it, open it with `open`, which starts it through Launch Services, never by running an app's binary yourself.

## Stdin

A program that your script starts takes the script's stdin. To stop that, close it with `</dev/null`, as in
`curl "$url" </dev/null`.

## Ids and permissions

- The id of an app is its bundle ID, such as `com.apple.Safari`, as in `openspot.app.front` and
  `openspot.attachment.pick`.
- A permission is one of macOS, which people give to Openspot, not to your spot, in System Settings › Privacy & Security.
  `openspot.access.change` names it by a word, such as `screen`.
- A command that macOS refused fails with `help=` set to the pane of System Settings that allows it.

## Variables

Your program gets these variables, as well as those of [The link](protocol.md#the-link):

| Variable          | Is                                                                 |
| ----------------- | ------------------------------------------------------------------ |
| `OPENSPOT_SH`     | The path of [the shell helper](#the-shell-helper).                 |
| `OPENSPOT_SWIFT`  | The path of [the Swift helper](#the-swift-helper).                 |
| `PATH`            | See below.                                                         |
| `LC_ALL`          | `en_US.UTF-8`.                                                     |

`PATH` holds, in order:

- the folder of the `openspot` command;
- the `PATH` Openspot started with;
- `/opt/homebrew/bin` and `/usr/local/bin`;
- `/usr/bin`, `/bin`, `/usr/sbin` and `/sbin`.

Your login shell's paths aren't on it.

## The shell helper

`. "$OPENSPOT_SH"` takes stdin once and gives you these functions. After that, take stdin only with `value` or
`openspot_input`.

| Function                                     | Does                                                                          |
| -------------------------------------------- | ----------------------------------------------------------------------------- |
| `value <name>`                               | Prints each value of an input, such as `value openspot.item.data.path`, or of a line, such as `value setting.city`. |
| `openspot_input`                             | Prints stdin as it came.                                                      |
| `openspot_has <name>`                        | Succeeds when stdin holds the input or the line, even empty, as a form's fields come. |
| `esc <text>`                                 | Prints words as one value, with its escapes.                                  |
| `openspot_kv <key> <value>`                  | Prints one line, with its value escaped.                                      |
| `openspot_item <id> <title> [detail] [icon] [key=value]...` | Prints a blank line, then one `item` block; `press=<title>` adds its `button=press`. |
| `openspot_items [kind]`                      | Prints a block for each line of stdin: id, title, detail, icon and `key=value` fields, split by tabs; `press=<title>` as in `openspot_item`. |
| `openspot_words <id> <words> <detail> [parent] [class]` | Prints a `text` of the words, then a `text` of `<id>-detail` in the detail's font and colour. |
| `openspot_group <id> <title> [parent]`       | Prints a group of a list: its heading, `<id>-head` in `font-section`, then its `box`. |
| `openspot_value <key> <text>`                | Prints each value of a key in a text, such as what a command printed.         |
| `openspot_rows <key>...`                     | Prints a line of tab-separated values for each block of stdin.                |
| `openspot_keep <file> [text]`                | Writes the text, or stdin, to the file whole, so a stop never leaves half of it. |
| `openspot_toggle <file> <line>`              | Adds the line to the file when the file lacks it, and takes it out when it holds it. |
| `openspot_foot <act> <title> <leave> <title> [wait]` | Prints the buttons at the foot of a sheet: the act on `⌘⏎`, when titled, then one that leaves. |
| `openspot_paste <text>`                      | Pastes the text into the front app. It needs `paste` in `[uses]`.               |
| `openspot_calls <function> "$@"`             | Runs the function for the first word, then serves each later call and event; see [Keep your spot running](../further/serving.md). |

`openspot_calls` keeps [what a server does](protocol.md#serve-later-calls): it waits for `serve=` before it ends call
0, marks each frame with its call, stops each program
that the function started for a call at its `stop=<n>`, and exits at `openspot.panel.away`. Outside Openspot, it runs
the function once and ends.

## The Swift helper

`$OPENSPOT_SWIFT` is one Swift file. Add it to the files that your spot's `build` compiles, and your program serves later
calls as `openspot_calls` does. It hands each call to your program with its id, its arguments and its inputs, prints
each frame of a call with its mark, and ends the call.
[Build a compiled spot](../further/swift.md) says how to build a Swift spot.
