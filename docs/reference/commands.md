# The openspot command

Your spot calls Openspot with the `openspot` command, the same one you run in Terminal.
`openspot help <noun>` prints a noun's verbs.

A spot's program calls Openspot like this:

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
| [What your spot keeps](commands-keep.md)       | Settings, files, caches, timers and the timeline.                                 |
| [What people work on](commands-work.md)        | The front app, the browser, attachments and the clipboard.                        |
| [Other spots and the Store](commands-spots.md) | `run`, `emit`, and adding, signing and reviewing spots, and the Store.            |
| [The Mac](commands-mac.md)                     | Permissions, calendars, reminders, the screen and windows.                        |
| [The panel and the app](commands-panel.md)     | The panel, its search and sessions, and the app, its updates, themes and account. |
| [Build and check](commands-build.md)           | The guide, checks, pictures and prompts.                                          |

Each command follows [How a call ends](../../app/Help/commands.md#how-a-call-ends), and these rules:

- A command that needs a [use](spot-toml.md#uses) runs only for a spot that lists it.
- A command that fails in a [read](protocol.md#the-words) says so; see
  [The commands that fail in a read](../../app/Help/commands.md#the-commands-that-fail-in-a-read).
- A command that only you can run fails for a spot, and works in Terminal.
- A command whose entry names no use, such as `notify` or `folder pick`, needs none.

## How a command ends

[How a call ends](../../app/Help/commands.md#how-a-call-ends) gives each exit code.

## Write a message

A notification or a failure line says what happened and what to do next, in one or two calm sentences.

- Say what still worked, and the step that fixes the rest.
- Put each key in backticks.
- The title says what happened, and the detail adds one fact or the next step.
- A failure line of an attachment source shows in three short lines at most.
- Keep it under 90 characters, since Openspot cuts a longer one.

<details>
<summary>Examples</summary>

- Instead of `Oops! Something went wrong.`, write `Openspot cannot find a screenshot.`
- Instead of `Error 1: osascript failed.`, write
  ``Copied, but Openspot cannot paste. Press `⌘V`, or allow Openspot in Accessibility.``

</details>
