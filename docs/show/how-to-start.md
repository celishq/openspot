# Show people how to start

A sheet with nothing in it yet can say what your spot does and how to start. A `box` with `role=guide` is that page: you
give its heading, its items and its buttons, and Openspot lays them out.

`plants.spot/spot.toml`:

```toml
main = "plants.sh"
title = "Plants"
icon = "leaf"

[actions.add]
```

`plants.spot/plants.sh`:

```sh
#!/bin/sh
. "$OPENSPOT_SH"
printf 'frame=\n\nbox=guide\nrole=guide\ntitle=Never forget to water a plant\n'
openspot_item name 'Name each plant and its days' '' leaf parent=guide
openspot_item wait 'See which one is thirsty today' '' drop parent=guide
openspot_item done 'Press Return once you water it' '' checkmark.circle parent=guide
printf '\nbutton=add\nparent=guide\ntitle=Add a Plant\nclass=bg-accent\n'
```

![The Plants sheet: a large heading, Never forget to water a plant, three rows, each a symbol in the accent colour and a line, and an Add a Plant button](../images/plants-guide.png)

A `detail` on the guide is a line under its heading, and one on an item is its second line. Any other block in the guide,
such as a `field`, goes between the items and the buttons.

To keep the guide off the panel, so that your spot takes no room there while it's empty, give it `class=card:hidden`.

## Set up after an install

To ask for settings as soon as people install your spot, list `"openspot.spot.install" = true` in `[on]`. Openspot runs
that word once, and it may open a sheet:

```sh norun
openspot.spot.install) openspot spot open "$OPENSPOT_ID" && openspot route push setup ;;
```

[After an install](../reference/protocol.md#after-an-install) says which installs send the word.

## See also

- [Boxes](../reference/blocks.md#boxes) has the rules of a guide.
- [Settings people choose](../remember/settings.md) keeps what people set up.
