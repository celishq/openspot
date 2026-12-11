#!/bin/sh
. "$OPENSPOT_SH"

# Finds the spots in a folder, at any depth, and keeps their ids. Return on one opens its page over Arrange, where
# Install is the review. Install All installs each one at once, since you picked the place. Openspot keeps the folder as
# a source, so it updates what you install. A GitHub link opens the review of its spots in the Store, and nothing
# updates them.

found="$OPENSPOT_DATA/found"

# Prints the spots of the store as blocks, with each one's ids among those in $1, or with store $2 when $1 is empty.
records() {
  openspot store list | awk -v ids="$(printf '%s' "$1" | tr '\n' ' ')" -v name="${2-}" 'BEGIN { RS = ""; FS = "\n"; n = split(ids, list, " "); for (i = 1; i <= n; i++) keep[list[i]] = 1 }
    { delete f
      for (i = 1; i <= NF; i++) { n = index($i, "="); f[substr($i, 1, n - 1)] = substr($i, n + 1) }
      if (ids != "" && !(f["item"] in keep)) next
      if (ids == "" && f["store"] != name) next
      printf "%s\t%s\t%s\t%s\t%s\n", f["item"], f["title"], f["icon"], f["added"], f["detail"] }'
}

# Prints the field, then the spots last found, each marked Installed once you have it.
page() {
  printf 'frame=\nclass=gap-section\n\nbox=ask\nclass=flex-row gap-inner\n\n'
  printf 'field=from\nparent=ask\nclass=grow\nplaceholder=A folder, or a GitHub link such as github.com/owner/repo/tree/main/spots\n'
  printf '\nbutton=look\nparent=ask\ntitle=Find Spots\nclass=bg-accent\nshortcut=cmd+return\nclose=false\nwait=Finding spots…\n'
  ids=$(cat "$found" 2>/dev/null)
  [ -n "$ids" ] || return 0
  printf '\nbutton=all\ntitle=Install All\nshortcut=cmd+shift+return\nclose=false\nwait=Installing…\n'
  printf '\nbox=list\nrole=list\nrecents=false\n'
  records "$ids" | while IFS="$(printf '\t')" read -r id title icon added detail; do
    printf '\n'
    openspot_kv item "$id"
    printf 'parent=list\n'
    openspot_kv title "$title"
    openspot_kv icon "${icon:-puzzlepiece.extension}"
    if [ "$added" = true ]; then printf 'detail=Installed\n'; else [ -z "$detail" ] || openspot_kv detail "$detail"; fi
  done
}

case "$1" in
  show) page ;;
  look | from)
    from=$(value input.from | awk '{ sub(/^[ \t]+/, ""); sub(/[ \t]+$/, ""); print }')
    [ -n "$from" ] || { page; exit 0; }
    case $from in /*) ;; *) exec openspot store open --file "$from" ;; esac
    openspot store add "$from" >/dev/null || exit 1
    records '' "$from" | cut -f 1 | openspot_keep "$found"
    page
    ;;
  press) exec openspot store open "$(value openspot.item)" ;;
  all)
    failed=
    for id in $(records "$(cat "$found" 2>/dev/null)" | awk -F '\t' '$4 != "true" { print $1 }'); do
      openspot store get "$id" --yes >/dev/null 2>&1 || failed="$failed $id"
    done
    [ -z "$failed" ] || openspot notify "Couldn't install:$failed. Press Return on one to see why."
    page
    ;;
  *)
    echo 'Import cannot do that.' >&2
    exit 1
    ;;
esac
