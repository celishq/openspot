#!/bin/sh
. "$OPENSPOT_SH"

# Asks for a folder or a GitHub link, then opens the review of its spots in the Store, where Get installs one. Openspot
# reads the folder or fetches the link once, and nothing updates what you install from it.

page() {
  printf 'frame=\nclass=gap-section\n\nbox=ask\nclass=flex-col gap-inner\n\n'
  printf 'field=from\nparent=ask\nvariant=multiline\nclass=h-24\nplaceholder=A folder, or a GitHub link such as github.com/owner/repo/tree/main/spots\n'
  printf '\nbutton=look\nparent=ask\ntitle=Find Spots\nclass=bg-accent\nshortcut=cmd+return\nclose=false\nwait=Finding spots…\n'
}

case "$1" in
  show) page ;;
  look | from)
    from=$(value input.from | awk '{ sub(/^[ \t]+/, ""); sub(/[ \t]+$/, ""); print }')
    [ -n "$from" ] || { page; exit 0; }
    exec openspot store open --file "$from"
    ;;
  *)
    echo 'Import cannot do that.' >&2
    exit 1
    ;;
esac
