# The openspot command

Your spot calls Openspot with the `openspot` command, the same one you run in Terminal.

```sh
openspot setting get token
openspot notify Saved.
```

`openspot help` lists the nouns, `openspot help <noun>` its verbs, and `openspot help <noun> <verb>` one verb with its
rules.

## What a command needs

Each page has a table of its commands:

| Column    | Says                                                                                                                                          |
| --------- | --------------------------------------------------------------------------------------------------------------------------------------------- |
| Use       | The [use](spot-toml.md#uses) your spot lists to run it. Terminal needs none.                                                                  |
| In a read | `Works`, `Fails`, or `Dry run`, which works only with `--dry-run`; see [The commands that fail in a read](#the-commands-that-fail-in-a-read). |
| Who       | `Any spot`, which includes you in Terminal, `You`, in Terminal or through Openspot's own spots, or `Openspot`, only its own spots.            |

`run`, `emit`, `pipe`, `media play`, `cache`, `timer`, `attachment add`, `timeline add` and `timeline picture --add` run
only from a spot, not in Terminal.

## The commands that fail in a read

A [read](protocol.md#the-words), such as `show`, `search`, `every` or an [event](protocol.md#events) whose mode is
read, changes nothing and opens nothing. So a call fails in it when it waits for people, captures the screen, changes the Mac, people's data or
Openspot, moves the flow of sheets, or opens a window or the panel.

## How a command ends

| Exit code | Means                                                                                                                                                                    |
| --------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `0`       | Done. An action's outputs are on stdout.                                                                                                                                 |
| `1`       | Failed, such as an action that answered `error=`. The message is on stderr.                                                                                              |
| `2`       | `openspot` doesn't take its words: an unknown verb, binding or action, or an input of the wrong type.                                                                    |
| `3`       | No answer came: the app is closed, the timeline is locked, or the action that `run` ran stopped or left out its outputs.                                                 |
| `4`       | People closed what it showed, such as the form of an action that `run` runs. It's not a failure.                                                                         |
| `5`       | Its time ran out, such as an alert that no one answered, or an action that `openspot spot run` stopped at its `timeout`. With `openspot run`, that action ends with `1`. |
| `6`       | [`file read`](commands-keep.md#file-read) can't read what is there.                                                                                                      |
| `130`     | You pressed Ctrl-C. The stopped work changes nothing.                                                                                                                    |

A spot's action ends with its own code: a script with its exit code, and JavaScript with the `code` of the error it
throws; see [Limits](javascript-api.md#limits).

## What each call shares

- A call that reads files or asks the Mac works whether Openspot runs or not. One that `openspot help --json` marks
  `needsApp` starts the app, and waits up to 10 seconds. Another that needs the app, such as `spot push` or
  `timeline list`, ends with code 3 when it's closed.
- `openspot --config <folder> <call>` reaches the Openspot that runs on that config folder. Within a spot, `openspot`
  reaches the app that ran the spot.
- An app is its bundle ID, such as `com.apple.Safari`.
- A call that lists or reports prints blocks, the format of a frame, or JSON with `--json` where its form takes it.
- A command that can't answer prints `status=<word>`, as [`translate text`](commands-mac.md#translate-text) does.
- Commands only grow; see [Versions](protocol.md#versions).
