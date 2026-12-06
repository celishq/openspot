#!/bin/sh
. "$OPENSPOT_SH"

# Prints one fact of the basics: its symbol, then its words.
fact() {
  printf '\nbox=%s\nparent=facts\nclass=flex-row items-center gap-3\n' "$1"
  printf '\npicture=%s-icon\nparent=%s\nclass=size-4 shrink-0 text-accent\nvalue=%s\n' "$1" "$1" "$2"
  printf '\nbox=%s-words\nparent=%s\nclass=grow\n' "$1" "$1"
  openspot_words "$1-title" "$3" "$4" "$1-words"
}

case "$1" in
  show)
    printf 'frame=\nclass=gap-0\n'
    printf '\nbox=head\nclass=gap-1.5 px-1.5 pt-2\n'
    printf '\ntext=title\nparent=head\nclass=font-heading\nvalue=A few keys work on every spot\n'
    printf '\nbox=facts\nclass=gap-4 px-1.5 pt-4\n'
    fact find magnifyingglass 'Type to find anything' 'Such as an app, a file or a setting.'
    fact use return 'Press Return to use a card' 'Each spot does its main thing.'
    fact menu command 'Press ⌘K to see every action' 'It shows what the selected card can do.'
    fact hand arrow.right.to.line 'Press Tab to hand over a copy' 'Copy a link, open Openspot, then pick a spot.'
    fact make plus 'Press ⌘N to make your own spot' 'Describe it, and your agent builds it.'
    fact done minus.circle 'Done? Take this card off the panel' 'Press ⌘K, choose Arrange, then drag it out.'
    ;;
  *)
    echo 'Learn the basics cannot do that.' >&2
    exit 1
    ;;
esac
