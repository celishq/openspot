#!/bin/sh
. "$OPENSPOT_SH"
input="$OPENSPOT_DATA/input"
kept="$OPENSPOT_DATA/items"
app=/System/Applications/Shortcuts.app

# Prints an item for each shortcut in a folder, or with "none" for each shortcut in no folder.
rows() {
  place=''
  [ "$1" = none ] || place="data.place=$1"
  shortcuts list --folder-name "$1" | LC_ALL=C tr -d '\t' | place=$place app=$app awk 'NF { printf "%s\t%s\t\t%s\t%s\n", $0, $0, ENVIRON["app"], ENVIRON["place"] }' | openspot_items
}

# Prints an item for each shortcut in no folder, then for each shortcut in each folder. It fails when Shortcuts gives no list.
all_rows() {
  folders=$(shortcuts list --folders) || return 1
  rows none
  printf '%s\n' "$folders" | while IFS= read -r folder; do
    [ -n "$folder" ] && rows "$folder"
  done
}

# Prints the head of the list: the files that the next run takes, when there are some, and the buttons.
head_of_list() {
  printf 'frame=\n'
  if [ -s "$input" ]; then
    count=$(wc -l <"$input" | tr -d ' ')
    if [ "$count" = 1 ]; then
      printf 'title=Run with %s\n' "$(esc "$(basename "$(cat "$input")")")"
    else
      printf 'title=Run with %s files\n' "$count"
    fi
    printf 'detail=Pick a shortcut\n\n'
    printf 'button=cancel\ntitle=Cancel\nshortcut=escape\nscope=spot\nclose=false\n\n'
  else
    printf '\n'
  fi
  printf 'button=press\ntitle=Run\n\n'
  printf 'button=clipboard\ntitle=Run with clipboard\nshortcut=cmd+return\n\n'
  printf 'button=edit\ntitle=Open in Shortcuts\nshortcut=cmd+e\n\n'
}

# Makes the folder of what a run takes and gives, which goes when the run ends.
work_folder() {
  work=$(mktemp -d) || exit 1
  trap 'rm -rf "$work"' EXIT
}

# Runs a shortcut with each file as its input, copies its result, and says what happened. A result that is no text stays
# on disk, since the clipboard holds only its place.
run() {
  name=$1
  shift
  out="$work/result"
  for path; do
    set -- "$@" -i "$path"
    shift
  done
  if ! shortcuts run "$name" "$@" -o "$out" </dev/null >/dev/null; then
    printf '%s stopped before it finished. Open it in Shortcuts to see which step failed.\n' "$name" >&2
    printf 'link=shortcuts://open-shortcut?name=%s\n' "$(jq -rn --arg name "$name" '$name | @uri')"
    exit 1
  fi
  if [ ! -s "$out" ]; then
    openspot notify "Ran $name."
    return
  fi
  case $(file -b --mime-type "$out") in
    text/*)
      openspot clipboard copy <"$out" || exit 1
      ;;
    *)
      kind=$(file -b --extension "$out")
      file="$(mktemp -d)/$(printf '%s' "$name" | tr / -)"
      [ "$kind" = '???' ] || file="$file.${kind%%/*}"
      mv "$out" "$file"
      openspot clipboard copy "$file" || exit 1
      ;;
  esac
  openspot notify "Copied the result of $name."
}

case "$1" in
  show)
    [ "$(value openspot.event)" = openspot.panel.open ] && rm -f "$input"
    head_of_list
    if [ -s "$kept" ]; then
      cat "$kept"
      [ "$(value openspot.event)" = openspot.panel.open ] && exit 0
      echo ---
      fresh=$(all_rows) || exit 0
      [ "$fresh" = "$(cat "$kept")" ] && exit 0
      head_of_list
    else
      fresh=$(all_rows) || exit 0
    fi
    printf '%s\n' "$fresh"
    printf '%s\n' "$fresh" >"$kept.$$" && mv "$kept.$$" "$kept"
    ;;
  press)
    name=$(value openspot.item)
    work_folder
    set --
    if [ -s "$input" ]; then
      taken="$work/taken"
      mv "$input" "$taken"
      while IFS= read -r path; do set -- "$@" "$path"; done <"$taken"
    fi
    run "$name" "$@"
    ;;
  clipboard)
    work_folder
    text="$work/clipboard.txt"
    openspot clipboard read >"$text"
    run "$(value openspot.item)" "$text"
    ;;
  edit)
    shortcuts view "$(value openspot.item)"
    ;;
  hand)
    { value files; echo; } >"$input.$$" && mv "$input.$$" "$input"
    ;;
  cancel)
    rm -f "$input"
    ;;
esac
