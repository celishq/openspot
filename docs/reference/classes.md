# Classes

A class sets how a block looks or where it shows, such as `class=flex-row gap-inner`.
[Lay out a sheet](../show/a-layout.md) puts them to use.

A row that uses a class of each family:

```ini
frame=
class=gap-inner

box=row
class=flex-row items-center gap-inner p-inner bg-tile rounded-inner

picture=art
class=size-10 text-accent
value=music.note

text=song
class=grow font-title truncate
value=Night drive

text=time
class=font-detail tabular-nums card:hidden
value=2:14 / 3:40
```

- The names are those of Tailwind CSS, except Openspot's own: `text-fit`, `animate-pulse`, `animate-layout`, each `font-`
  class that isn't a weight, each `text-` and `bg-` class that names a colour or a fill of the theme, such as
  `text-primary` and `bg-tile`, and each class that ends in `inner`, `section`, `card` or `tile`.
- Openspot's prefixes are its own too, except `hover:`, `focus:` and `dark:`. Tailwind calls `pressed:` `active:`, and
  `selected:` `aria-selected:`.
- Each size and colour comes from the theme people choose.
- Openspot skips a class that isn't listed, such as `w-[120px]`, and `openspot check spots` names it.

## Layout

| Class                                                     | Is                                                                     |
| --------------------------------------------------------- | ---------------------------------------------------------------------- |
| `flex-col`, `flex-row`                                    | A column, a box's default, or a row. |
| `grid`, `grid-cols-<n>`                                   | A grid of `<n>` columns. |
| `col-span-<n>`, `row-span-<n>`                            | The cells a block covers in a grid. |
| `relative`                                                | A box of layers, one over the other. |
| `absolute`, `inset-0`, `top-0`, `right-0`, `bottom-0`, `left-0` | A layer pinned to its box, or to one edge. |
| `hidden`, `flex`                                          | Hides a block, or shows it again. |
| `items-start`, `items-center`, `items-end`, `items-stretch` | Where a box places its blocks across its line. |
| `justify-start`, `justify-center`, `justify-end`, `justify-between` | Where a box places its blocks along its line. |
| `self-start`, `self-center`, `self-end`, `self-stretch`   | Where one block sits in a larger box. |
| `grow`                                                    | Takes the free space of its row or column. |
| `shrink-0`                                                | Never shrinks. |
| `aspect-square`                                           | As wide as it's high. |

`<n>` is a count from 1 to 12.

## Space and size

| Class                                                     | Is                                                                     |
| --------------------------------------------------------- | ---------------------------------------------------------------------- |
| `p-<s>`, `px-<s>`, `py-<s>`, `pt-<s>`, `pr-<s>`, `pb-<s>`, `pl-<s>` | The space inside a block. |
| `gap-<s>`, `gap-x-<s>`, `gap-y-<s>`                       | The space between the blocks of a box. |
| `gap-inner`, `p-inner`                                    | Openspot's space inside a section. |
| `gap-section`, `p-section`                                | Openspot's space between sections. |
| `w-<z>`, `h-<z>`, `size-<z>`                              | The width, the height, or both. |
| `min-w-<z>`, `max-w-<z>`                                  | The least and the most width. |
| `min-h-<z>`                                               | The least height. |

#### The steps of `<s>` and `<z>`

- `<s>` is a step of Tailwind's scale, each 4 points: `0`, `0.5`, `1`, `1.5`, `2`, `2.5`, `3`, `3.5`, `4` to `12`,
  then `14`, `16`, `20` and on by 4 to `64`, then `72`, `80` and `96`.
- `<s>` is also `inner` or `section`, as in `px-inner` or `gap-x-section`.
- `<z>` is a step, `full`, `px` for one line, or a share: `1/2`, `1/3`, `2/3`, `1/4` or `3/4`.
- A block keeps its `min-h-<z>` when its box lacks room.
- A card starts with space inside its frame: 22 points at its sides, so it lines up with the search field, and 13 at its
  top and bottom. A small card has 7 all around. A `p-` class on the frame replaces it on the edges it names, such as
  `card:px-0`, or on one size, such as `large:p-0`.
- Use `gap-inner` between the rows of one form. A row with a title and a control, such as a choice or a switch, is
  taller than its words, so `gap-section` looks twice as wide there. Keep `gap-section` for the space between sections.

## Words

| Class                                                     | Is                                                                     |
| --------------------------------------------------------- | ---------------------------------------------------------------------- |
| `font-title`                                              | Openspot's font of a title. |
| `font-detail`                                             | Openspot's font of a second line. |
| `font-value`                                              | Openspot's font of a value. |
| `font-number`                                             | Openspot's font of a big number. |
| `font-section`                                            | Openspot's font of a section head. |
| `font-heading`, `font-subheading`                         | Openspot's fonts of a sheet's heading and subheading. |
| `font-display`                                            | One line that leads its card or sheet, such as the time of a timer, as big as its room. |
| `font-medium`, `font-semibold`, `font-bold`               | The weight of the words. |
| `text-left`, `text-center`, `text-right`                  | Where the words sit. |
| `truncate`                                                | Words cut at one line. |
| `uppercase`                                               | Words in capitals. |
| `line-clamp-<n>`                                          | Words cut at `<n>` lines. |
| `text-fit`                                                | With `truncate` or `line-clamp-<n>`, words shrink to 60% at least before they are cut. |
| `tabular-nums`                                            | Digits of one width. |
| `animate-pulse`                                           | An icon breathes, layer by layer, while the spot shows. |
| `animate-layout`                                          | On the frame, the blocks that a new frame adds or drops fade, and the rest slide. |
| `sr-only`                                                 | Words that don't show, but VoiceOver reads. |
| `text-primary`, `text-secondary`                          | The colour of words, and of a second line. |
| `text-accent`, `text-good`, `text-warn`, `text-bad`       | Words in that colour. |

## Fills, edges and corners

| Class                                                     | Is                                                                     |
| --------------------------------------------------------- | ---------------------------------------------------------------------- |
| `bg-tile`                                                 | A tile, the fill of a grouped part. |
| `bg-inset`                                                | The darker fill of a part that holds a thing. |
| `bg-track`                                                | The fill of an empty bar, or of a symbol's circle on a card. |
| `bg-accent`                                               | The main button's fill. `openspot check` fails when two buttons of a sheet have it. |
| `bg-good`, `bg-warn`, `bg-bad`                            | A fill of `good`, `warn` or `bad`. |
| `bg-transparent`                                          | No fill. |
| `bg-current`, `bg-current/<p>`                            | A fill of the block's `color`, at `<p>` percent. |
| `backdrop-blur`                                           | A blur of what's behind. |
| `opacity-<p>`                                             | An opacity of `<p>` percent. |
| `border`                                                  | A line around the block. |
| `border-current`                                          | The `border` in the block's `color`, else its words' colour. |
| `overflow-hidden`                                         | Cuts what reaches past its edge. |
| `overflow-y-auto`                                         | A box whose blocks scroll up and down. |
| `rounded-card`, `rounded-inner`                           | A card's corner, and a part's inside it. |
| `rounded-tile`                                            | An icon tile's corner, as in Settings, at any size. |
| `rounded-full`, `rounded-none`                            | A round end, and a square corner. |

#### Colours, steps and edges

- Words on `bg-accent`, `bg-good`, `bg-warn` or `bg-bad` are white unless a `text-` class says.
- `bg-current` takes the colour of the words when the block has no `color`.
- `<p>` goes in steps of 5.
- `overflow-y-auto` scrolls only when the blocks need more height.
- `rounded-full` on a button makes a chip, or a round button of its `icon` when it has no `title`.
- A field's look, such as `slider`, is its [`variant`](blocks.md#fields), not a class.

## Prefixes

A prefix applies a class only in a place or a state, such as `card:hidden` or `hover:bg-accent`.

| Prefix                                                    | Applies                                                                |
| --------------------------------------------------------- | ---------------------------------------------------------------------- |
| `card:`, `sheet:`, `menubar:`, `notification:`, `peek:`, `attachments:` | In that [place](../../SPOTS.md#places). |
| `menubar:sheet:`                                          | In the sheet that opens from the menu bar. |
| `hint:`                                                   | In the panel's hint, while its card, or its page, is selected. |
| `small:`, `wide:`, `square:`, `strip:`, `large:`          | On a card of that size. |
| `hover:`                                                  | While the pointer is over it. |
| `pressed:`                                                | While it's pressed. |
| `selected:`                                               | While it, or the block or card it's in, is selected. |
| `focus:`                                                  | While it has the keys. |
| `dark:`, `light:`                                         | In the Mac's dark or light look. |

#### How prefixes combine, and the menu bar

- Prefixes combine, as in `card:hover:bg-tile`.
- With no block of `menubar:flex`, the menu bar shows the spot's icon, or nothing for a spot with
  [`menubar = true`](spot-toml.md#menubar). There, a ring shows as a small ring, a
  `variant=series` as its last 8 bars, and an item as its title after a dot of its `color`.
- With `class=hidden hint:flex`, a `text` or an `item` gives its words to the hint, before the keys. Openspot lays out
  the hint. A `button` with the class and a [card key](blocks.md#buttons), such as `shortcut=backspace`, works by that key,
  and shows only in the hint.
- A class with more prefixes wins over one with fewer.

