# Attach what people work on

People open the panel over the app they work in. A source spot puts what they work on there, such as the front tab, in
the panel's field as a chip. People press Tab, and the panel lists each spot and action that takes it. Return hands it to one.

You'll build Page Title, which takes the front tab and copies its title. Browser Tab, which comes with Openspot, is the
source.

## Take a value

`page-title.spot/spot.toml`:

```text
main = "page-title.sh"
title = "Page Title"
icon = "textformat"

[uses]
clipboard = "Copies the title of the page."

[actions.copy-title]
title = "Copy title"
offers = ["attachments"]
inputs.url = { type = "url", required = true }
```

`page-title.spot/page-title.sh`:

```text
#!/bin/sh
. "$OPENSPOT_SH"
case "$1" in
  copy-title)
    printf '%s' "$(value openspot.title)" | openspot clipboard copy
    openspot notify "Copied the title."
    ;;
esac
```

Open the panel over Safari, press Tab, and pick Copy title. It copies the
title of the tab.

## How it takes it

An action shows as a row under the chip when it has a `title` and one required input of the chip's kind: `url`, `text`,
`[file]` for files, or `attachment`, which takes [any kind](#take-any-kind). Its other inputs are optional.

[`takes`](../reference/spot-toml.md#actionsid) narrows the action to some types of value. `takes = ["image"]` shows it only for a picture.

The row shows the action's title, with your spot's title
under it. When people pick it, Openspot runs the action with the value and the chip's title on stdin:

```ini
input.url=https://example.com/a
input.openspot.title=Example
```

The same action shows in the `⌘K` menu of a row whose value it takes, after the row's own acts. A row of the panel's search
works the same, and Tab on it hands its value. `⌘K` on the chip lists every action that takes its value.

`input.url` is the input your action declares, and `input.openspot.title` is the chip's title, which Openspot adds. Openspot closes the panel first, so a paste or a key that
the action sends goes to the app in front.

Files reach your spot in one way: an action whose input has type `[file]`. A chip, a Tab and a drop of files on your
card all run it, with one `input.file=` line for each file:

```toml
[actions.resize]
title = "Resize"
takes = ["png", "jpg"]
inputs.file = { type = "[file]", required = true }
```

Every such action of your spot can take files, and `takes` narrows each one. A drop on your card picks by the files:

```text
drop of photo.png on the card
  ├─ one action takes it ───▶ it runs at once
  └─ several take it ───────▶ the ⌘K menu opens with only those actions,
                              and photo.png attached as a chip; Return runs the first
```

## Offer an action

Such an action is also a command that people run from the search, the `⌘K` menu or a key. With
`offers = ["attachments"]`, it shows only for a chip. A [`pattern`](../reference/spot-toml.md#an-input) shows it only for
the values that match. Use it for an action that needs the value, such as Approve.

`review.spot/spot.toml`:

```toml
main = "review.sh"
title = "Review"
icon = "checkmark.seal"

[actions.approve]
title = "Approve"
offers = ["attachments"]
confirm = "Press again to approve"
inputs.url = { type = "url", required = true, pattern = "^https://github\\.com/.+/pull/\\d+" }
```

`review.spot/review.sh`:

```text
#!/bin/sh
. "$OPENSPOT_SH"
case "$1" in
  approve)
    gh pr review --approve "$(value input.url)"
    openspot notify "Approved $(value openspot.title)."
    ;;
esac
```

Open the panel over a pull request and press Tab. Approve shows first, with Review under it. Return asks for a second
press, since the action has `confirm`. Then Openspot runs `approve` with the value and the chip's title.

People take every such action of your spot out of these menus with the Context Menu switch on its page in Settings,
or with `openspot setting set --spot <id> menu false`.

Openspot's own actions for the value's type come first, such as Open and Copy URL for a link, in the order the person keeps for that type ([Hand what you work on to a spot](../../MANUAL.md#hand-what-you-work-on-to-a-spot)). Then the actions whose `pattern` matches, then the other actions. The list holds five rows at most.

## Take any kind

An input of type `attachment` takes a link, a text or files, so one action shows for every chip. An input named `page`
comes as one line of the chip's kind, `input.page.url=` or `input.page.text=`, or `input.page.file=` once for each
file, with the chip's title as `input.openspot.title=`:

```toml
[actions.keep]
title = "Keep for later"
offers = ["attachments"]
inputs.page = { type = "attachment", required = true }
```

A timer of such an action takes the same lines, such as `openspot timer add <time> keep page.url=https://example.com`.

## Open your sheet on the value

With `close = false`, the panel stays open, and Return opens your sheet on the chip's value in place of running the
action. Until the sheet closes, each call of it, such as `show`, its typed text or a press, gets the value as the
action would, with `input.openspot.app=`, the bundle ID of the app the chip came from. Use it for an action that needs a choice from people first, such as when to snooze.
The sheet shows Loading… until `show` answers. When `show` prints a [form](../act/forms.md), the form opens in place of the
list, Return calls the action the form names with its values and the chip's value, and Esc closes the sheet. While
that action runs, Save shows the form's `wait`, such as `wait=Reading the page`, until it answers, with the next form or
with nothing. When your spot already has every value, it calls the action itself, with no form.

```toml
[actions.snooze]
title = "Snooze…"
offers = ["attachments"]
close = false
inputs.page = { type = "attachment", required = true }
```

## Give a value

A source has `attachment` in its `[uses]`, and puts one value in the field with `openspot attachment add`. It reads in one of
two ways:

- `"openspot.attachment.pick"` takes a regular expression of the bundle ID of the front app, or `"browsers"`, which matches each
  browser that Openspot reads, with those that people add in
  [config.toml](../../MANUAL.md#hand-what-you-work-on-to-a-spot). Its chip shows at once when the panel opens over a
  matching app, and the source runs `openspot.attachment.pick` only when Tab first picks the chip in that open of the
  panel. Use it for a read that is slow or that asks the app, such as its front tab.
- `"openspot.panel.open" = true` runs `show` each time the panel opens, and its chip shows when it adds a value. Use it for a read
  that is quick and that you want ready, such as the clipboard. A source ties itself to an app only with `"openspot.attachment.pick"`.

`clock-tab.spot/spot.toml`:

```text
main = "clock-tab.sh"
title = "Clock Tab"

[uses]
attachment = "Puts the time in the panel's field over Clock."

[on]
"openspot.attachment.pick" = "^com\\.apple\\.clock$"
```

`clock-tab.spot/clock-tab.sh`:

```text
#!/bin/sh
case "$1" in
  openspot.attachment.pick) openspot attachment add text="$(date +%H:%M)" title="The time" app=com.apple.clock ;;
esac
```

- `openspot attachment add` takes `file=` once for each file, `url=` or `text=`, with `title=`, the words under the field,
  `app=`, the bundle ID of the app whose icon the chip shows, and `icon=`, which takes what `icon` in `spot.toml`
  takes. With none of these, it takes them on stdin, as `openspot browser tab` prints them, and adds nothing when stdin
  holds no value.
- Each call adds a chip of its own, and several `file=` in one call make one chip of all the files. A chip's id comes
  from its value, so a value added again in the same open stays one chip. `--id <id>`, before the value, names the chip,
  and a later call with the same id replaces it.
- A chip lasts until the panel closes. `--for <time>`, such as `--for 90` or `--for 2m`, keeps it that long instead, also
  across opens of the panel, and it leaves when its time ends, even while the panel shows. Files gives each new file the
  time it has left of its 2 minutes.
- After the value, on stdin, more blocks draw what the chip holds under the field in place of its title, where a class
  with the [`attachments:`](../reference/classes.md#prefixes) prefix applies. They take `text`, `number` and `picture` blocks and a
  first block of the frame's own keys, such as `class`, in the room of two lines. A block of any other kind fails with
  exit code 2:

  ```text
  printf 'url=%s\ntitle=%s\n\ntext=host\nvalue=%s\n' "$url" "$title" "$host" | openspot attachment add
  ```

- The chip shows the value's `icon=`, else the spot's own picture when its `icon` is a file or a picture, else the icon
  of the app in front when the value is of that app, else the spot's symbol.
- `openspot browser tab` and `openspot selection read` read what people work on inside Openspot. A source needs
  `context` in its `[uses]`, and `openspot attachment add` takes what it prints. Each read names its app by its bundle ID,
  which `openspot.attachment.pick` gets as `input.openspot.value`:

  ```text
  openspot.attachment.pick) tab=$(openspot browser tab "$(value openspot.value)") && printf '%s\n' "$tab" | openspot attachment add ;;
  ```

  `openspot browser tabs <app>` prints each tab of each window. [Commands](../reference/commands.md) lists what each
  one prints.

- Only `openspot front app` reads which app is in front. An `openspot.panel.open` source reads it first, then the reader of that app:

  ```text
  show)
    app=$(openspot front app | sed -n 's/^app=//p')
    [ -n "$app" ] || exit 0
    { openspot selection read "$app" && echo "title=Selected"; } | openspot attachment add
    ;;
  ```

- While `openspot.attachment.pick` runs, the field says `Reading <app>…`. When it adds nothing, the field says `Nothing to attach from
  <app>`. When it fails, or gives no answer in 3 seconds by default, the field shows why, such as `Openspot can't read Safari. Allow it in Openspot's settings.`
  when `openspot browser tab` fails since Openspot may not read it yet. That failure carries its fix, so the first row is
  `Allow Automation`, and Return opens Settings where people allow it; the next Tab reads again.
- A source that fails with an `error=` block that has `link=<url>`, or after an `openspot` command that failed with one, shows that fix as the
  first row under the field while the field is empty. A failure with no fix gets the row `Open Settings`, which opens the
  source's page in Settings. Both hold for `openspot.attachment.pick` and for `show` of an `openspot.panel.open` source.
- A chip shows only when a spot has a row for it. A source runs only when some spot has a row for some
  kind.
- A source stays off the panel and out of the search, unless it has a sheet of its own, with `"openspot.sheet.open"` or
  `"openspot.sheet.text"`: then it is also a card, as Files is. People hide or show its chip on its page in Settings, as
  [Hand what you work on to a spot](../../MANUAL.md#hand-what-you-work-on-to-a-spot) says. A hidden source runs no
  `openspot.attachment.pick` and no `show` at the open of the panel, and gives no chip. Its spot stays on. `openspot setting set --spot <id> attachment false` hides it, and
  `openspot setting set --spot <id> attachment true` shows it again.

## Hand on a row

A row of a list can stand for a value, as a chip does. Give it `url=`, `text=` or `file=`:

```ini
item=a
title=A page
url=https://example.com/a
```

People select the row and press Tab. The sheet closes, the value shows as your spot's chip in the field, and the list
shows each action and spot that takes it. Return hands it on with the row's title, as it does for a chip. Tab does
nothing on a row that no spot on the panel takes.

## Next

- [Use another spot](other-spots.md)
- [spot.toml](../reference/spot-toml.md)
