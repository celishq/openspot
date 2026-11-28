#!/bin/sh
# Lists the files of the watched folders, newest first, and puts each file that arrived within the last 2 minutes in
# the panel's field, as one chip, where Tab offers it to each spot that takes files. A file is as new as the latest of three dates:
# when it came into its folder (Spotlight's date added, else its birth), when you last opened it (Spotlight's last used
# date, which counts only your own opens) and when it last changed. Its row says which one and how long ago.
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

offer() {
  within=$(value setting.within)
  now=$(date +%s)
  new=$(folders | while IFS= read -r dir; do
    [ -d "$dir" ] && find "$dir" -mindepth 1 -maxdepth 1 ! -name '.*' ! -name '*.crdownload' ! -name '*.download' ! -name '*.part' -exec stat -f '%B %N' {} + 2>/dev/null
  done | awk -v since=$((now - ${within:-120})) '$1 >= since' | sort -rn | cut -d ' ' -f 2-)
  [ -n "$new" ] || return 0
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
}

# Prints the 200 files with the latest birth or change, as `birth<TAB>change<TAB>path`, newest first.
candidates() {
  folders | while IFS= read -r dir; do
    [ -d "$dir" ] && find "$dir" -mindepth 1 -maxdepth 1 ! -name '.*' ! -name '*.crdownload' ! -name '*.download' ! -name '*.part' -exec stat -f '%B	%m	%N' {} + 2>/dev/null
  done | awk -F '\t' '{ print ($1 > $2 ? $1 : $2) "\t" $0 }' | sort -rn | cut -f 2- | head -n 200
}

list() {
  query=$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')
  printf 'button=reveal\ntitle=Show in Finder\nshortcut=cmd+return\n\n'
  printf 'button=copy\ntitle=Copy path\nshortcut=cmd+shift+c\n\n'
  files=$(candidates | awk -F '\t' -v query="$query" '{ name = $3; sub(/.*\//, "", name) } query == "" || index(tolower(name), query) { print }')
  [ -n "$files" ] || return 0
  printf '%s\n' "$files" | cut -f 3 | tr '\n' '\0' | xargs -0 mdls -name kMDItemDateAdded -name kMDItemLastUsedDate 2>/dev/null \
    | RECENT_FILES=$files awk -v now="$(date +%s)" -v home="$HOME" '
        function epoch(s,  y, m, d) {
          if (s !~ /^[0-9]/) return 0
          y = substr(s, 1, 4) + 0; m = substr(s, 6, 2) + 0; d = substr(s, 9, 2) + 0
          if (m <= 2) { y--; m += 12 }
          return (365 * y + int(y / 4) - int(y / 100) + int(y / 400) + int((153 * (m - 3) + 2) / 5) + d - 719469) * 86400 \
            + substr(s, 12, 2) * 3600 + substr(s, 15, 2) * 60 + substr(s, 18, 2)
        }
        function ago(t,  s) {
          s = now - t
          if (s < 60) return "just now"
          if (s < 3600) return int(s / 60) " min ago"
          if (s < 86400) return int(s / 3600) " h ago"
          return int(s / 86400) " d ago"
        }
        BEGIN { count = split(ENVIRON["RECENT_FILES"], rows, "\n") }
        { value = $0; sub(/^[^=]*= /, "", value) }
        /^kMDItemDateAdded/ { added[++a] = epoch(value) }
        /^kMDItemLastUsedDate/ { used[++u] = epoch(value) }
        END {
          for (i = 1; i <= count; i++) {
            split(rows[i], part, "\t")
            path = part[3]
            when = part[1] > added[i] ? part[1] : added[i]; word = "Added"
            if (used[i] > when) { when = used[i]; word = "Opened" }
            if (part[2] > when) { when = part[2]; word = "Modified" }
            folder = path; sub(/\/[^\/]*$/, "", folder)
            if (index(folder, home) == 1) folder = "~" substr(folder, length(home) + 1)
            name = path; sub(/.*\//, "", name)
            printf "%d\t%s\t%s\t%s · %s\t%s\tfile=%s\n", when, path, name, word " " ago(when), folder, path, path
          }
        }' \
    | sort -t '	' -k 1,1 -rn | head -n 50 | cut -f 2- | LC_ALL=C tr -d '\000-\010\013-\037' | openspot_items
}

screenshot() {
  folders | while IFS= read -r dir; do
    [ -d "$dir" ] && find "$dir" -mindepth 1 -maxdepth 1 -type f -exec stat -f '%m %N' {} + 2>/dev/null
  done | sort -rn | cut -d ' ' -f 2- | while IFS= read -r f; do
    xattr -p com.apple.metadata:kMDItemScreenCaptureType "$f" >/dev/null 2>&1 && { echo "$f"; break; }
  done
}

main() {
  case "$1" in
    attachment.offer) offer ;;
    show) list "" ;;
    sheet.text) list "$(value value)" ;;
    press) open "$(value item)" ;;
    reveal) open -R "$(value item)" ;;
    copy)
      value item | openspot clipboard copy
      openspot toast Copied
      ;;
    paste) openspot clipboard copy "$(value file)" && openspot clipboard paste ;;
    paste-screenshot)
      file=$(screenshot)
      [ -n "$file" ] || { echo "Openspot cannot find a screenshot or a screen recording." >&2; exit 1; }
      openspot clipboard copy "$file" && openspot clipboard paste
      ;;
  esac
}

openspot_serve main "$@"
