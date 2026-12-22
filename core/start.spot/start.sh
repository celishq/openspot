#!/bin/sh
. "$OPENSPOT_SH"

case "$1" in
  show)
    printf 'frame=\n\nbox=guide\nrole=guide\ntitle=A few keys work on every spot\n'
    openspot_item find 'Type to find anything' 'Such as an app, a file or a setting.' magnifyingglass parent=guide
    openspot_item use 'Press Return to use a card' 'Each spot does its main thing.' return parent=guide
    openspot_item menu 'Press ⌘K to see every action' 'It shows what the selected card can do.' command parent=guide
    openspot_item hand 'Press Tab to hand over a copy' 'Copy a link, open Openspot, then pick a spot.' arrow.right.to.line parent=guide
    openspot_item make 'Press ⌘N to make your own spot' 'Describe it, and your agent builds it.' plus parent=guide
    openspot_item done 'Done? Take this card off the panel' 'Press ⌘K, choose Arrange, then drag it out.' minus.circle parent=guide
    ;;
  *)
    echo 'Get started cannot do that.' >&2
    exit 1
    ;;
esac
