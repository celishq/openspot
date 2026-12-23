# What people work on

These commands read the app, the browser tab, the selection and the clipboard that people work with:

```sh
openspot front app
openspot browser tab com.apple.Safari
openspot clipboard read --within 2m
```

| Noun         | Does                                    |
| ------------ | --------------------------------------- |
| `front`      | Prints the app in front.                |
| `browser`    | Reads, opens and closes browser tabs.   |
| `selection`  | Prints what is selected.                |
| `attachment` | Puts a value in the field.              |
| `clipboard`  | Copies, pastes and reads the clipboard. |
| `date`       | Reads a date from words.                |
| `channel`    | Lists your channels, and answers a message. |

<details>
<summary><code>front app</code> — Prints the app in front of Openspot.</summary>

## front app

`openspot front app`

Needs `context`. Works in a read. Any spot can run it.

Prints the `app=` bundle ID, `name=` and `path=` of the app in front of Openspot, or nothing.

- It fails in `show` while Openspot may not read it yet. So do `browser tab`, `browser tabs` and `selection read`.

</details>

<details>
<summary><code>browser tab</code> — Prints the front tab of a browser.</summary>

## browser tab

`openspot browser tab <app>`

Needs `context`. Works in a read. Any spot can run it.

Prints the `url=`, `title=` and `app=` of the front tab of the browser, or nothing when it is not running.

</details>

<details>
<summary><code>browser tabs</code> — Prints each tab of a browser.</summary>

## browser tabs

`openspot browser tabs <app>`

Needs `context`. Works in a read. Any spot can run it.

Prints a record for each tab of each window of the browser.

- Each has `url=`, `title=`, `window=` (1 is the front window), `index=`, `active=` and `app=`.

</details>

<details>
<summary><code>browser page</code> — Prints the tab that shows a page.</summary>

## browser page

`openspot browser page <url> [--html]`

Needs `context`. Works in a read. Any spot can run it.

Prints the `url=`, `title=` and `app=` of the open tab that shows the page, in any browser, or with `--html` the HTML
of its page. It prints nothing when no tab shows it.

</details>

<details>
<summary><code>selection read</code> — Prints what is selected in an app.</summary>

## selection read

`openspot selection read <app>`

Needs `context`. Works in a read. Any spot can run it.

Prints what is selected in the app, and its `app=`: a `file=` for each file selected in Finder, or the `text=`
selected in another app.

- It prints nothing when the app is not running or has no selection.

</details>

<details>
<summary><code>browser open</code> — Opens a page in a browser.</summary>

## browser open

`openspot browser open <url> [--app <app>]`

Needs `browser`. Fails in a read. Any spot can run it.

Opens a page in the browser, or in the default browser.

</details>

<details>
<summary><code>browser close</code> — Closes the front tab of a browser.</summary>

## browser close

`openspot browser close <app> [--url <url>]`

Needs `browser`. Fails in a read. Any spot can run it.

Closes the front tab of the browser's front window, with `--url` only while it shows the page, and prints
`closed=true` or `false`.

</details>

<details>
<summary><code>attachment add</code> — Puts a value in the field.</summary>

## attachment add

`openspot attachment add [--id <id>] [--for <time>] <kind>=<value>... [title=<words>] [app=<app>] [icon=<icon>]`

Needs `attachment`. Works in a read. Any spot can run it.

Puts a value in the panel's field as an [attachment](../connect/a-source.md#give-a-value).

- It works in `show` and `openspot.attachment.pick`.
- `file=`, `url=` or `text=` is the value. Give `file=` once for each file; several make one attachment.
- `title=` is the words under the field. `app=` is the app whose icon the attachment shows. `icon=` is as
  [`icon`](spot-toml.md#icon) in `spot.toml`.
- With no arguments, it reads the same lines on stdin, as `browser tab` prints them. No value there adds nothing.
- Blocks on stdin after the value are what the attachment holds, drawn under the field in two lines with the
  [`attachments:`](classes.md#prefixes) prefix. Only `text`, `number` and `picture` blocks may follow a first block of
  frame keys, such as `class`. Another kind fails with exit code 2.
- `--id` names the attachment, so a later add with that id replaces it. Without it, the id comes from the value, so the
  same value stays one attachment.
- `--for`, such as `90` or `2m`, keeps it that long, across opens, even while the panel shows. With none, it lasts until
  the panel closes. Files gives each new file the rest of its 2 minutes.
- The attachment shows the value's `icon=`. Without one, it shows the spot's `icon` when that's an image file, then the
  icon of the app in front when the value comes from it, then the spot's symbol.
- An attachment shows only when some spot has an item for it, and a source runs only when some spot has an item for
  some kind.
- While a source runs `openspot.attachment.pick`, or `show` on `openspot.panel.open`, the field says
  `Reading <app>…`. When it adds nothing, the field says `Nothing to attach from <app>`.
- When the run fails, or gives no answer in 3 seconds by default, the field says why. While the field is empty, the
  first item is the fix: the `link=` of its `error=` or of a failed `openspot` command, such as Allow Automation, or
  else Open Settings at the source's page. The next Tab reads again.
- People hide a source's attachment in its Settings, or with `openspot setting set --spot <id> attachment false`;
  `true` shows it again. A hidden source runs nothing when the panel opens, and its spot stays on.

</details>

<details>
<summary><code>attachment add clipboard</code> — Puts the clipboard in the field.</summary>

## attachment add clipboard

`openspot attachment add clipboard [--within <age>]`

Needs `attachment`. Works in a read. Any spot can run it.

Puts the [clipboard](#the-clipboard) in the field as an attachment. It also needs `clipboard`.

</details>

<details>
<summary><code>clipboard copy</code> — Copies a file, words or stdin.</summary>

## clipboard copy

`openspot clipboard copy [file] [--text <words>] [--secret]`

Needs `clipboard`. Fails in a read. Any spot can run it.

Copies the file as Finder does, the words of `--text`, or stdin.

Stdin that holds a PNG, JPEG, HEIC or TIFF copies as a picture, which pastes into an app such as Preview. Other bytes
copy as text, and empty stdin copies nothing.

`--secret` copies words, such as a sign-in code, that no clipboard history and no other device keeps. After a minute the clipboard
takes back what it held before, unless something else was copied since.

</details>

<details>
<summary><code>clipboard paste</code> — Pastes into the front app.</summary>

## clipboard paste

`openspot clipboard paste [file] [--text <words>]`

Needs `paste`. Fails in a read. Any spot can run it.

Pastes the clipboard into the front app, or into the app that was in front when Openspot showed.

- It never pastes into Openspot.
- With a file or `--text`, it pastes that instead, marked so that no clipboard history keeps it, then puts back what
  the clipboard held.

</details>

<details>
<summary><code>clipboard read</code> — Prints the text on the clipboard.</summary>

## clipboard read

`openspot clipboard read [--within <age>] [--blocks]`

Needs `clipboard-read`. Works in a read. Any spot can run it.

Prints the text on the clipboard.

- `--blocks` prints the copy as `timeline add` takes it: `text=`, `url=` or `file=` once for each file, with `app=`
  and `icon=`.

</details>

<details>
<summary><code>date read</code> — Prints the date that words name.</summary>

## date read

`openspot date read [--morning h:mm] [--evening h:mm] [--later hours] [--weekend saturday|sunday] [words...]`

Needs no use. Works in a read. Any spot can run it.

Prints the date the words name, such as `25 dec`, `2h`, `251226`, `later`, `the weekend`, `3 days ago` or
`morgen 15:00`, as `item`, `time` and `at` in ISO 8601.

- `item` is `yyyy-MM-dd`, with `HH:mm` in the zone of the Mac when the words name a time.
- A day with no time comes at the morning.
- Six or eight digits are a date in the order of the region.
- `--morning` (8:00) and `--evening` (19:00) set those times, `--later` (3) the hours that `later` waits, and
  `--weekend` (saturday) the day the weekend starts.
- With no words, it reads each line of stdin and prints a block for each, with `words=`.
- It prints nothing when the words are more than a date.

</details>

<details>
<summary><code>channel list</code> — Lists your channels.</summary>

## channel list

`openspot channel list`

Needs no use. Works in a read. Any spot can run it.

Prints an `item` for each channel, whose id is its address, with `title`, `web`, the address to send to, and `keep`, how many
seconds a message waits. A spot sees only the channels that people picked for it.

</details>

<details>
<summary><code>channel add</code> — Adds a channel.</summary>

## channel add

`openspot channel add <name> [--keep <age>]`

Needs no use. Fails in a read. Only you can run it.

Makes the channel on the server and prints it as `channel list` does. `--keep` takes 1 minute to 7 days, such as `10m`. Without
it, a message waits for a day.

</details>

<details>
<summary><code>channel remove</code> — Removes a channel.</summary>

## channel remove

`openspot channel remove <channel>`

Needs no use. Fails in a read. Only you can run it.

Its address stops, what waits there goes, and each spot that took it loses it.

</details>

<details>
<summary><code>channel answer</code> — Answers a message.</summary>

## channel answer

`openspot channel answer <message> [--version <version>] [--text <words>] [--once]`

Needs no use. Fails in a read. Any spot can run it.

Gives the sender the text, or stdin without `--text`. A spot answers only a message of a channel that people picked for it. `--version` is
the `input.openspot.version` of the words you answer, so an answer to earlier words fails. It ends with code 1 and says why when the message has an answer, changed,
was taken back or ran out of time. When Openspot can't reach the server, the command ends well, and Openspot sends the answer again until it arrives, also after a
restart. If it then comes too late, a notification says so. With `--once`, Openspot tries one time, and the command ends with code 5 when it can't
reach the server. See [Answer a message](../connect/channels.md#answer-a-message).

</details>

## The clipboard

- `--within` takes only a copy that Openspot first saw within the age, such as `90`, `2m`, `1h` or `1d`.
- `--blocks` saves an image to a file, and `app=` and `icon=` name the app in front at the copy.
- `--blocks` prints nothing for a password, a one-time code or a text over 25 MB.
- `attachment add clipboard` adds nothing for a password or a one-time code.
- Its attachment keeps the first million characters of a text. The spot that takes it gets the whole text, read at the
  hand-on, when an image is saved to a file too.
- When your spot's timeline holds the copy before it, within the same age, that copy shows as a second attachment.
