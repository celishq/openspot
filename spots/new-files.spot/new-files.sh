#!/bin/sh
# Puts each file that arrived in a watched folder within the last 2 minutes in the panel's field, as one chip, where Tab
# offers it to each spot that takes files. A file is new by its birth, since Spotlight can lag behind a file that just
# arrived. A hidden file and a download that is still coming are never new. `folders` gives the watched folders to
# Recents, which lists their files.
. "$OPENSPOT_SH"

capture() {
  dir=$(defaults read com.apple.screencapture "$1" 2>/dev/null || defaults read com.apple.screencapture location 2>/dev/null || echo "$HOME/Desktop")
  case "$dir" in "~"*) dir="$HOME${dir#\~}" ;; esac
  printf '%s\n' "${dir%/}"
}

folders() {
  chosen=$(value setting.folders)
  if [ -n "$chosen" ]; then
    printf '%s\n' "$chosen"
  else
    { printf '%s\n%s\n' "$HOME/Downloads" "$HOME/Desktop"; capture location-screenshot; capture location-screenrecording; } | awk '!seen[$0]++'
  fi
}

main() {
  case "$1" in
    show)
      within=$(value setting.within)
      now=$(date +%s)
      new=$(folders | while IFS= read -r dir; do
        [ -d "$dir" ] && find "$dir" -mindepth 1 -maxdepth 1 ! -name '.*' ! -name '*.crdownload' ! -name '*.download' ! -name '*.part' -exec stat -f '%B %N' {} + 2>/dev/null
      done | awk -v since=$((now - ${within:-120})) '$1 >= since' | sort -rn | cut -d ' ' -f 2-)
      [ -n "$new" ] || exit 0
      set --
      count=0
      while IFS= read -r file; do
        set -- "$@" "file=$file"
        count=$((count + 1))
        name=${file##*/}
      done <<END
$new
END
      [ "$count" -gt 1 ] && name="$count new files"
      openspot attachment add "$@" "title=$name"
      ;;
    folders)
      folders | while IFS= read -r dir; do openspot_kv out.folders "$dir"; done
      ;;
  esac
}

openspot_serve main "$@"
