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

## What each command needs

| Command                    | Use              | In a read | Who      |
| -------------------------- | ---------------- | --------- | -------- |
| `front app`                | `context`        | Works     | Any spot |
| `browser tab`              | `context`        | Works     | Any spot |
| `browser tabs`             | `context`        | Works     | Any spot |
| `browser page`             | `context`        | Works     | Any spot |
| `selection read`           | `context`        | Works     | Any spot |
| `browser open`             | `open`           | Fails     | Any spot |
| `browser close`            | `apps`           | Fails     | Any spot |
| `attachment add`           | None             | Works     | Any spot |
| `attachment add clipboard` | None             | Works     | Any spot |
| `clipboard copy`           | None             | Fails     | Any spot |
| `clipboard paste`          | `paste`          | Fails     | Any spot |
| `clipboard read`           | `clipboard-read` | Works     | Any spot |

<details>
<summary><code>front app</code> — Prints the app in front of Openspot.</summary>

## front app

`openspot front app`

It prints the `app=` bundle ID, `name=` and `path=` of the app, or nothing. In `show`, it fails while Openspot may not
read the app yet. So do `browser tab`, `browser tabs` and `selection read`.

</details>

<details>
<summary><code>browser tab</code> — Prints the front tab of a browser.</summary>

## browser tab

`openspot browser tab <app> [--description]`

It prints the tab's `url=`, `title=` and `app=`, or nothing when the browser isn't running. `--description` also reads the
page for its `site=` and `description=`, and leaves out each one the page doesn't give. A Chromium browser gives them only
while it allows JavaScript from Apple Events.

</details>

<details>
<summary><code>browser tabs</code> — Prints each tab of a browser.</summary>

## browser tabs

`openspot browser tabs <app>`

Each tab of each window is a record with `url=`, `title=`, `window=` (1 is the front window), `index=`, `active=` and
`app=`.

</details>

<details>
<summary><code>browser page</code> — Prints the tab that shows a page.</summary>

## browser page

`openspot browser page <url> [--html]`

It prints the `url=`, `title=` and `app=` of the open tab that shows the page, in any browser, or nothing when no tab
does. `--html` prints the HTML of its page instead.

</details>

<details>
<summary><code>selection read</code> — Prints what is selected in an app.</summary>

## selection read

`openspot selection read <app>`

It prints the `app=`, and a `file=` for each file selected in Finder, or the `text=` selected in another app. It prints
nothing when the app isn't running or has no selection.

</details>

<details>
<summary><code>browser open</code> — Opens a page in a browser.</summary>

## browser open

`openspot browser open <url> [--app <app>]`

`--app` is the bundle ID of a browser, which it starts when it isn't running. Without `--app`, it opens the page in the
default browser. To open a page in the default
browser, plain [`open`](commands-keep.md#open) does the same. A spot that lists its sites in
[`[uses.open]`](spot-toml.md#usesopen) opens only their pages.

</details>

<details>
<summary><code>browser close</code> — Closes the front tab of a browser.</summary>

## browser close

`openspot browser close <app> [--url <url>]`

It prints `closed=true` or `closed=false`. With `--url`, it closes the front tab only while it shows that page. A spot
with the old `browser` use may still call it.

</details>

<details>
<summary><code>attachment add</code> — Puts a value in the field.</summary>

## attachment add

`openspot attachment add [--id <id>] [--for <time>] [<key>=<value>...]`

It works in `show` and `openspot.attachment.pick`. [Put what people work on in the field](../connect/a-source.md) shows
it at work.

| Key                      | Holds                                                                                                                                                                                                  |
| ------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `file=`, `url=`, `text=` | The value. `file=` once for each file makes one attachment.                                                                                                                                            |
| `title=`                 | The words under the field.                                                                                                                                                                             |
| `site=`, `description=`  | What a page says of itself, for [the action that takes it](../connect/attachments.md#how-it-takes-it).                                                                                                 |
| `app=`                   | The app whose icon the attachment shows.                                                                                                                                                               |
| `icon=`                  | An [`icon`](spot-toml.md#icon). Without one, the attachment shows the spot's `icon` when that's an image file, then the icon of the app in front when the value comes from it, then the spot's symbol. |

- With no keys, it reads the same lines on stdin, as `browser tab` prints them. No value there adds nothing.
- Blocks on stdin after the value are what the attachment holds, drawn under the field in two lines with the
  [`attachments:`](classes.md#prefixes) prefix. Only `text`, `number` and `picture` blocks may follow a first block of
  frame keys, such as `class`. Another kind fails with exit code 2.
- `--id` names the attachment, so a later add with that id replaces it. Without it, the same value stays one attachment.
- `--for`, such as `90` or `2m`, keeps it that long, across opens, even while the panel shows. Without it, it lasts until the panel closes.
- An attachment shows only when some spot has an item for it, and a source runs only when some spot has an item for some
  kind.
- While a source runs, the field says `Reading <app>…`, and `Nothing to attach from <app>` when it adds nothing. When
  the run fails, or gives no answer in 3 seconds by default, the field says why. While the field is empty, the first
  item is the fix: the `link=` of the failure, or else Open Settings at the source's page. The next Tab reads again.
- `openspot setting set --spot <id> attachment false` hides a source's attachment, as its Settings do. The source then
  runs nothing when the panel opens, and its spot stays on.

</details>

<details>
<summary><code>attachment add clipboard</code> — Puts the clipboard in the field.</summary>

## attachment add clipboard

`openspot attachment add clipboard [--within <age>]`

It also needs `clipboard-read`. `--within` takes only a copy that Openspot first saw within the age, such as `90` or
`2m`.

- It adds nothing for a password or a one-time code.
- The attachment keeps the first million characters of a text. The spot that takes it gets the whole text, read at the
  hand-on, when an image is saved to a file too.
- When your spot's timeline holds the copy before it, within the same age, that copy shows as a second attachment.

</details>

<details>
<summary><code>clipboard copy</code> — Copies files, words or stdin.</summary>

## clipboard copy

`openspot clipboard copy [file]... [--text <words>] [--secret]`

It copies each file as Finder does, the words of `--text`, or stdin.

- Stdin that holds a PNG, JPEG, HEIC or TIFF copies as a picture. Other bytes copy as text, and empty stdin copies
  nothing.
- `--secret` copies words, such as a sign-in code, that no clipboard history and no other device keeps. After a minute
  the clipboard takes back what it held before, unless something else was copied since.

</details>

<details>
<summary><code>clipboard paste</code> — Pastes into the front app.</summary>

## clipboard paste

`openspot clipboard paste [file]... [--text <words>]`

It pastes into the app in front, or the one that was in front when Openspot showed, and never into Openspot. Files,
`--text` or the text on stdin, as `-`, are pasted in place of the clipboard: no clipboard history keeps it, and the
clipboard takes back what it held half a second later. The command doesn't wait for that, but the next `clipboard` command does.

</details>

<details>
<summary><code>clipboard read</code> — Prints the text on the clipboard.</summary>

## clipboard read

`openspot clipboard read [--within <age>] [--blocks]`

- `--within` takes only a copy that Openspot first saw within the age, such as `90`, `2m`, `1h` or `1d`.
- `--blocks` prints the copy as `timeline add` takes it: `text=`, `url=`, or `file=` once for each file, with the `app=`
  in front at the copy and its `icon=`. It saves an image to a file that your spot can read, and prints nothing for a
  password, a one-time code or a text over 25 MB.

</details>
