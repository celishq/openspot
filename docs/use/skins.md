# Dress Openspot in a skin

A skin is the surface of your look: a picture under your spots, its material, stickers on the panel, and a card look for
any spot. A card look is a picture and stickers for one card. Your card looks sit in one library, so any spot can wear
any card look.

You dress your panel in Settings › Appearance. [Change the look of Openspot](themes.md) says how to open it, and how
to pick, save and name a look.

## Wear a photo

Click Add Picture… under Surface, or drop a photo on the desktop in Arrange. Openspot guesses its material, such as soft
fur or liquid water, and wears it. Then change the part of the photo that shows, its Placement, Saturation, Dim and
Zoom, and its material and sliders.

## Give one spot a look of its own

Click its card, on the panel or on a shelf. Its name shows at the top of the tools, with Same as All, Plain, your card
looks and New Look under Look. Same as All takes its own look away, and Plain shows the picture of the panel alone. On
a card look, you change its material, its picture and its stickers there, and every spot that wears it changes with
it. To go back, click All Spots, press Esc, or click the desktop.

## Place a sticker

Click a sticker under Stickers, or Choose File… to add one from your Mac. A sticker of the panel sits on the panel, and
a sticker of a card look sits on the card of each spot that wears it.

- To move a sticker, drag it. To change its size, pinch, and to turn it, rotate on the trackpad.
- To change more, click the sticker: Size, Rotation, Opacity, Layer and Flip. Remove Background cuts the photo around
  its subject.
- A sticker of a card look keeps a place of its own on each size of card. To hide it on a size, click that size under
  Show On.
- To delete a sticker, click it, then press ⌫ or click Remove.

## The files of a skin

A skin is a folder, such as `skins/Winter.skin` in the folder of your config, with its pictures and a `skin.toml`. A
card look is a folder of `looks`, such as `looks/Fur.look`, with a `look.toml` of the same keys.

```toml
picture = "snow.png"
material = "soft"
look = "Fur"

[looks]
weather = "Water"
notes = false

[[sticker]]
picture = "eyes.gif"
part = "cards"
x = 0.5
y = 0
size = 64
small = { x = 0.5, y = 0.2, size = 40 }
large = { hidden = true }
```

| Key                                        | Is                                                                                       |
| ------------------------------------------ | ---------------------------------------------------------------------------------------- |
| `picture`                                  | A picture of the folder under the spots. A skin of stickers alone has none.              |
| `material`                                 | `flat`, the picture alone, which is the default, `soft`, `hard` or `liquid`.             |
| `x`, `y`, `zoom`, `colour`, `dim`         | The part of the picture that shows, its colour from `0` to `2`, and the shade under the words from `0` to `1`. Each material adds its own numbers, such as `fluffiness` of `soft`. |
| `lay`                                      | `panel`, once over the panel, which is the default, `cards`, over each card, or `pieces`, a piece on each. |
| `look`                                     | The card look of all spots, by its name in `looks`. With none, they wear the picture of the panel. |
| `[looks]`                                  | The card look of one spot, by its id, or `false` for the picture of the panel alone.     |
| `theme`                                    | The [theme](themes.md) that the look wears with this skin, by its name.                 |
| `saved`                                    | `true` once you save the skin. A skin without it is a draft.                             |
| `bare`                                     | `true` once you remove the picture of a card look, so the card shows the plain Openspot material, not the picture of the panel. |
| `[[sticker]]`                              | A picture or a GIF of the folder: `part`, `field`, `cards` or `panel`, `x` across and `y` down from `-0.5` to `1.5`, `size` in points from `8` to `400`, `rotation`, `opacity`, `mirror`, `depth`, `front`, `inside` or `behind`, and `hidden`. |
| `small`, `wide`, `square`, `strip`, `large` | In a sticker, its `x`, `y`, `size` and `hidden` on a card of that size.                 |

`openspot skin use <folder>` wears a skin. With `--spot <id>` and a folder of `looks`, that spot wears the card look.
