#!/bin/sh
printf 'frame=\nclass=gap-part\n\nfield=search\ntype=search\n\n'
printf 'items=a\nclass=grid grid-cols-7\n\n'
printf 'button=press\nparent=a\ntitle=Copy\n\n'
printf 'button=paste\nparent=a\ntitle=Paste\nshortcut=cmd+return\n\n'
printf 'button=tone-none\nparent=a\ntitle=Yellow\n\nbutton=tone-light\nparent=a\ntitle=Light skin tone\n\n'
printf 'button=tone-medium-light\nparent=a\ntitle=Medium-light skin tone\n\nbutton=tone-medium\nparent=a\ntitle=Medium skin tone\n\n'
printf 'button=tone-medium-dark\nparent=a\ntitle=Medium-dark skin tone\n\nbutton=tone-dark\nparent=a\ntitle=Dark skin tone\n\n'
for glyph in '😀:grinning face' '😂:face with tears of joy' '😍:smiling face with heart-eyes' '🥳:partying face' '😎:smiling face with sunglasses' '🤔:thinking face' '😴:sleeping face' \
  '👍:thumbs up' '👋🏽:waving hand' '🙏:folded hands' '🎉:party popper' '❤️:red heart' '🔥:fire' '✨:sparkles'; do
  printf 'item=%s\nparent=a\nclass=sr-only\ntitle=%s\nicon=%s\n\n' "${glyph%%:*}" "${glyph#*:}" "${glyph%%:*}"
done
