# What people work on

These commands read the app, the browser tab, the selection and the clipboard that people work with:

```sh
openspot front app
openspot browser tab com.apple.Safari
openspot clipboard read --within 2m
```

| Command | What it does |
| --- | --- |
| [`front app`](#front-app) | Prints the app in front of Openspot. |
| [`browser tab`](#browser-tab) | Prints the front tab of a browser. |
| [`browser tabs`](#browser-tabs) | Prints each tab of a browser. |
| [`browser page`](#browser-page) | Prints the tab that shows a page. |
| [`selection read`](#selection-read) | Prints what is selected in an app. |
| [`browser open`](#browser-open) | Opens a page in a browser. |
| [`browser close`](#browser-close) | Closes the front tab of a browser. |
| [`attachment add`](#attachment-add) | Puts a value in the field. |
| [`attachment add clipboard`](#attachment-add-clipboard) | Puts the clipboard in the field. |
| [`clipboard copy`](#clipboard-copy) | Copies a file, words or stdin. |
| [`clipboard paste`](#clipboard-paste) | Pastes into the front app. |
| [`clipboard read`](#clipboard-read) | Prints the text on the clipboard. |
| [`date read`](#date-read) | Prints the date that words name. |

## front app

`openspot front app`

Prints the `app=` bundle ID, `name=` and `path=` of the app in front of Openspot, or nothing. Needs `context`.

- It fails in `show` while Openspot may not read it yet. So do `browser tab`, `browser tabs` and `selection read`.

## browser tab

`openspot browser tab <app>`

Prints the `url=`, `title=` and `app=` of the front tab of the browser, or nothing when it is not running. Needs
`context`.

## browser tabs

`openspot browser tabs <app>`

Prints a record for each tab of each window of the browser. Needs `context`.

- Each has `url=`, `title=`, `window=` (1 is the front window), `index=`, `active=` and `app=`.

## browser page

`openspot browser page <url> [--html]`

Prints the `url=`, `title=` and `app=` of the open tab that shows the page, in any browser, or with `--html` the HTML
of its page. It prints nothing when no tab shows it.

## selection read

`openspot selection read <app>`

Prints what is selected in the app, and its `app=`: a `file=` for each file selected in Finder, or the `text=`
selected in another app. Needs `context`.

- It prints nothing when the app is not running or has no selection.

## browser open

`openspot browser open <url> [--app <app>]`

Opens a page in the browser, or in the default browser. Needs `browser`.

## browser close

`openspot browser close <app> [--url <url>]`

Closes the front tab of the browser's front window, with `--url` only while it shows the page, and prints
`closed=true` or `false`. Needs `browser`.

## attachment add

`openspot attachment add [--id <id>] [--for <time>] <kind>=<value>... [title=<words>] [app=<app>] [icon=<icon>]`

Puts a value in the panel's field as an [attachment](../connect/a-source.md#give-a-value). Needs `attachment`.

<details><summary>Details</summary>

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
- A source stays off the panel and out of search, unless `"openspot.sheet.open"` or `"openspot.sheet.text"` in
  `[on]` gives it a sheet.
- People hide a source's attachment in its Settings, or with `openspot setting set --spot <id> attachment false`;
  `true` shows it again. A hidden source runs nothing when the panel opens, and its spot stays on.

</details>

## attachment add clipboard

`openspot attachment add clipboard [--within <age>]`

Puts the [clipboard](#the-clipboard) in the field as an attachment. Needs `attachment` and `clipboard`.

## clipboard copy

`openspot clipboard copy [file] [--text <words>]`

Copies the file as Finder does, the words of `--text`, or stdin. Needs `clipboard`. Fails in a read.

Stdin that holds a PNG, JPEG, HEIC or TIFF copies as a picture, which pastes into an app such as Preview. Other bytes
copy as text, and empty stdin copies nothing.

## clipboard paste

`openspot clipboard paste [file] [--text <words>]`

Pastes the clipboard into the front app, or into the app that was in front when Openspot showed. Needs `paste`. Fails
in a read.

- It never pastes into Openspot.
- With a file or `--text`, it pastes that instead, marked so that no clipboard history keeps it, then puts back what
  the clipboard held.

## clipboard read

`openspot clipboard read [--within <age>] [--blocks]`

Prints the text on the clipboard. Needs `clipboard`.

- `--blocks` prints the copy as `timeline add` takes it: `text=`, `url=` or `file=` once for each file, with `app=`
  and `icon=`.

## date read

`openspot date read [--morning h:mm] [--evening h:mm] [--later hours] [--weekend saturday|sunday] [words...]`

Prints the date the words name, such as `25 dec`, `2h`, `251226`, `later`, `the weekend`, `3 days ago` or
`morgen 15:00`, as `item`, `time` and `at` in ISO 8601.

<details><summary>Details</summary>

- `item` is `yyyy-MM-dd`, with `HH:mm` in the zone of the Mac when the words name a time.
- A day with no time comes at the morning.
- Six or eight digits are a date in the order of the region.
- `--morning` (8:00) and `--evening` (19:00) set those times, `--later` (3) the hours that `later` waits, and
  `--weekend` (saturday) the day the weekend starts.
- With no words, it reads each line of stdin and prints a block for each, with `words=`.
- It prints nothing when the words are more than a date.

</details>

## The clipboard

- `--within` takes only a copy that Openspot first saw within the age, such as `90`, `2m`, `1h` or `1d`.
- `--blocks` saves an image to a file, and `app=` and `icon=` name the app in front at the copy.
- `--blocks` prints nothing for a password, a one-time code or a text over 25 MB.
- `attachment add clipboard` adds nothing for a password or a one-time code.
- Its attachment keeps the first million characters of a text. The spot that takes it gets the whole text, read at the
  hand-on, when an image is saved to a file too.
- When your spot's timeline holds the copy before it, within the same age, that copy shows as a second attachment.
