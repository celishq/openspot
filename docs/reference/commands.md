# The openspot command

Your spot calls Openspot with the `openspot` command, the same one you run in Terminal.
`openspot help` lists the nouns, `openspot help <noun>` its verbs, and `openspot help <noun> <verb>` the entry of a verb.

```sh
openspot setting get token
openspot cache get line
openspot timer add 2026-11-24T09:25:00+01:00 remind words="Stand-up in 5 minutes"
openspot notify Saved.
```

The commands come in these groups:

| Page                                           | Holds                                                                             |
| ---------------------------------------------- | --------------------------------------------------------------------------------- |
| [What your spot shows](commands-show.md)       | The sheet, notifications and live media.                                          |
| [What your spot keeps](commands-keep.md)       | Settings, actions, files, caches, timers and the timeline.                         |
| [What people work on](commands-work.md)        | The front app, the browser, attachments and the clipboard.                        |
| [Other spots and the Store](commands-spots.md) | `run`, `emit`, and adding, signing and reviewing spots, and the Store.            |
| [The Mac](commands-mac.md)                     | Permissions, calendars, reminders, the screen and windows.                        |
| [The panel and the app](commands-panel.md)     | The panel, its search and sessions, and the app, its updates, themes, setups and account. |
| [Build and check](commands-build.md)           | The guide, checks, pictures and prompts.                                          |

Each command follows these rules:

- A command that needs a [use](spot-toml.md#uses) runs only for a spot that lists it.
- A command that fails in a [read](protocol.md#the-words) says so; see
  [The commands that fail in a read](#the-commands-that-fail-in-a-read).
- A command that only you can run fails for a spot, and works in Terminal.
- A command whose entry names no use, such as `notify` or `folder pick`, needs none.
- `run`, `emit`, `pipe`, `media play`, `cache`, `timer`, `attachment add`, `timeline add` and `timeline picture --add` run
  only from a spot, not in Terminal.

## How a command ends

A call ends with one of these exit codes:

| Exit code | Means                                                                                          |
| --------- | ---------------------------------------------------------------------------------------------- |
| `0`       | Done. An action's outputs are on stdout.                                                       |
| `1`       | Failed, such as an action that answered `error=`. The message is on stderr.                    |
| `2`       | `openspot` doesn't take its words: an unknown verb, binding or action, or an input of the wrong type. |
| `3`       | No answer came: the app is closed, the timeline is locked, or the action that `run` ran stopped or left out its outputs. |
| `4`       | The person closed what it showed, such as the form of an action that `run` runs. It's not a failure. |
| `5`       | Its time ran out, such as an alert that no one answered, or an action that `openspot spot run` stopped at its `timeout`. With `openspot run`, that action ends with `1`. |
| `130`     | You pressed Ctrl-C.                                                                            |

- A spot's action ends with its own code: a script with its exit code, and JavaScript with the `code` of the error it
  throws; see [Limits](javascript-api.md#limits).
- Words that `openspot` doesn't take print the verbs of the noun they name, or the command they're closest to.
- `--help` after a noun or a verb prints what `openspot help` prints for it. `openspot help --json` prints each verb
  with its form, its gist, its effect and whether it needs the app.
- A call that reads files or asks the Mac gives the same answer whether Openspot is running or not. A call that
  `openspot help --json` marks `needsApp` starts the app, and waits up to 10 seconds. Another call that needs the app,
  such as `spot push` or `timeline list`, ends with code 3 when it's closed. Ctrl-C stops a call, and the stopped work changes nothing.
- `openspot --config <folder> <call>` reaches the Openspot that runs on that config folder. Within a spot, `openspot`
  reaches the app that ran the spot.
- In each command, an app is its bundle ID, such as `com.apple.Safari`.
- A capability that can't answer prints `status=<word>`, as [`translate text`](commands-mac.md#translate-text) does.
- Each call that lists or reports, such as `app status`, `power readings`, `account show`, `spot list`, `spot stats`,
  `store list`, `setting list`, `theme list` and `setup list`, prints blocks, the format of a frame. `--json` prints JSON.
- Commands only grow; see [Versions](protocol.md#versions).

## The commands that fail in a read

A read, such as `show`, `search`, `every` or an event's handler, changes nothing and opens nothing. So a call fails in
it when it waits for the person, captures the screen, changes the Mac, the person's data or Openspot, moves the flow of
sheets, or opens a window or the panel. Each such entry on these pages says "Fails in a read".

## Write a message

A notification or a failure line says what happened and what to do next, in one or two calm sentences.

- Say what still worked, and the step that fixes the rest.
- Put each key in backticks.
- The title says what happened, and the detail adds one fact or the next step.
- A failure line of an attachment source shows in two lines at most.
- Keep it under 90 characters.

- Instead of `Oops! Something went wrong.`, write `Openspot cannot find a screenshot.`
- Instead of `Error 1: osascript failed.`, write
  ``Copied, but Openspot cannot paste. Press `⌘V`, or allow Openspot in Accessibility.``

