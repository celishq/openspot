#!/bin/sh
# Finds a file, or lists the files you used lately when the search is empty.
# With an empty search it lists the files of the watched folders and the files you opened in your home folder in the
# last 14 days, newest first. A file is as new as the latest of three dates: when it arrived (its birth), when you last
# opened it (Spotlight's last used date, which counts only your own opens) and when it last changed. Its row says which
# one and how long ago.
# A search finds names whose words start with each word you type, with Spotlight, in your home folder. The whole name
# comes first, then a name that starts with the search, then the rest, each newest first. When Spotlight indexing is
# off, a row says so and the search covers only the watched folders.
# Each file that arrived in a watched folder within the last 2 minutes goes in the panel's field, as one chip, where Tab
# offers it to each spot that takes files.
# It reads no folder until you first open it, since macOS asks for each one: that first open keeps Downloads, Desktop and
# the folders of screenshots and screen recordings as the watched folders, which you change in its Settings.
. "$OPENSPOT_SH"

capture() {
  dir=$(defaults read com.apple.screencapture "$1" 2>/dev/null || defaults read com.apple.screencapture location 2>/dev/null || echo "$HOME/Desktop")
  case "$dir" in "~"*) dir="$HOME${dir#\~}" ;; esac
  printf '%s\n' "${dir%/}"
}

folders() {
  chosen=$(value setting.folders)
  [ -z "$chosen" ] || printf '%s\n' "$chosen"
  [ -z "$kept" ] || printf '%s\n' "$kept"
}

begin() {
  [ -f "$OPENSPOT_DATA/opened" ] && return
  : > "$OPENSPOT_DATA/opened"
  [ -n "$(value setting.folders)" ] && return
  kept=$({ printf '%s\n%s\n' "$HOME/Downloads" "$HOME/Desktop"; capture location-screenshot; capture location-screenrecording; } | awk '!seen[$0]++')
  openspot setting set folders "$kept"
}

# Keeps the paths on stdin that a person looks for: none in ~/Library, in a hidden folder, inside a package such as an
# app, in node_modules, and no download that is still coming.
kept() {
  LC_ALL=C grep -v -F -e "$HOME/Library/" -e '/.' -e '.app/' -e '.bundle/' -e '.framework/' -e '/node_modules/' | LC_ALL=C grep -v -e '\.crdownload$' -e '\.download$' -e '\.part$'
}

watched() {
  folders | while IFS= read -r dir; do
    [ -d "$dir" ] && find "$dir" -mindepth 1 -maxdepth 1 2>/dev/null
  done | kept
}

# Prints each path on stdin as `arrival<TAB>change<TAB>path`.
dated() {
  tr '\n' '\0' | xargs -0 stat -f '%B	%m	%N' 2>/dev/null
}

indexed() {
  mdutil -s "$HOME" 2>/dev/null | grep -q 'Indexing enabled'
}

offer() {
  within=$(value setting.within)
  new=$(watched | dated | awk -F '\t' -v since=$(($(date +%s) - ${within:-120})) '$1 >= since' | sort -rn | cut -f 3)
  [ -n "$new" ] || return 0
  set --
  while IFS= read -r file; do set -- "$@" "file=$file"; done <<END
$new
END
  openspot attachment add "$@"
}

# Prints the last time you opened each file whose path comes on stdin, one line each, empty when Spotlight has none. It
# reads them in one call, and gives none when that call missed a file, such as one gone since, so no line is out of place.
used() {
  paths=$(cat)
  dates=$(printf '%s\n' "$paths" | tr '\n' '\0' | xargs -0 mdls -raw -nullMarker '' -name kMDItemLastUsedDate 2>/dev/null | tr '\0' '\n'; echo x)
  dates=${dates%x}
  [ "$(printf '%s\n' "$dates" | wc -l)" -eq "$(printf '%s\n' "$paths" | wc -l)" ] && printf '%s\n' "$dates"
}

# Prints the dated files to list, given the words and whether Spotlight indexing is on: with no words, the 200 of the watched folders with the latest arrival or change and
# the files opened in the last 14 days; with words, Spotlight's matches in the home folder, or the files of the watched
# folders when Spotlight indexing is off.
found() {
  if [ -z "$1" ]; then
    {
      watched | dated | awk -F '\t' '{ print ($1 > $2 ? $1 : $2) "\t" $0 }' | sort -rn | cut -f 2- | head -n 200
      [ "$2" = on ] && mdfind -onlyin "$HOME" 'kMDItemLastUsedDate >= $time.today(-14)' 2>/dev/null | kept | head -n 300 | dated
    } | awk -F '\t' '!seen[$3]++'
  elif [ "$2" = on ]; then
    predicate=$(printf '%s' "$1" | awk '{ for (i = 1; i <= NF; i++) printf "%skMDItemDisplayName == \"%s*\"cdw", (i > 1 ? " && " : ""), $i }')
    mdfind -onlyin "$HOME" "$predicate" 2>/dev/null | kept | head -n 500 | dated
  else
    watched | dated
  fi
}

list() {
  words=$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | tr -d '"\\*')
  printf 'button=reveal\ntitle=Show in Finder\nshortcut=cmd+r\n\n'
  printf 'button=copy\ntitle=Copy path\nshortcut=cmd+shift+c\n\n'
  spotlight=off
  indexed && spotlight=on
  if [ -n "$words" ] && [ "$spotlight" = off ]; then
    printf 'item=spotlight\ntitle=Spotlight indexing is off\ndetail=Files searches only the watched folders. Turn on indexing in System Settings.\nicon=exclamationmark.magnifyingglass\n\n'
  fi
  files=$(found "$words" "$spotlight")
  [ -n "$files" ] || return 0
  RECENT_FILES=$files RECENT_USED=$(printf '%s\n' "$files" | cut -f 3 | used) awk -v now="$(date +%s)" -v home="$HOME" -v words="$words" '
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
        function rank(name,  stem, spaced, i) {
          if (count == 0) return 0
          stem = tolower(name); sub(/\.[^.]*$/, "", stem)
          spaced = " " tolower(name); gsub(/[^a-z0-9]/, " ", spaced)
          for (i = 1; i <= count; i++) if (!index(spaced, " " typed[i])) return -1
          if (stem == words) return 3
          return index(stem, words) == 1 ? 2 : 1
        }
        BEGIN {
          count = split(words, typed, " ")
          total = split(ENVIRON["RECENT_FILES"], rows, "\n")
          split(ENVIRON["RECENT_USED"], dates, "\n")
          for (i = 1; i <= total; i++) {
            split(rows[i], part, "\t")
            path = part[3]
            name = path; sub(/.*\//, "", name)
            score = rank(name)
            if (score < 0) continue
            when = part[1]; word = "Added"
            used = epoch(dates[i])
            if (used > when) { when = used; word = "Opened" }
            if (part[2] > when) { when = part[2]; word = "Modified" }
            folder = path; sub(/\/[^\/]*$/, "", folder)
            if (index(folder, home) == 1) folder = "~" substr(folder, length(home) + 1)
            printf "%d\t%d\t%d\t%s\t%s\t%s · %s\t%s\tfile=%s\n", score, when, length(path), path, name, word " " ago(when), folder, path, path
          }
        }' \
    | sort -t '	' -k 1,1rn -k 2,2rn -k 3,3n | head -n 50 | cut -f 4- | LC_ALL=C tr -d '\000-\010\013-\037' | openspot_items
}

main() {
  case "$1" in
    show)
      case "$(value event)" in
        panel.open) offer ;;
        *)
          begin
          list ""
          ;;
      esac
      ;;
    sheet.text) list "$(value value)" ;;
    press)
      case "$(value item)" in
        spotlight) open "x-apple.systempreferences:com.apple.Spotlight-Settings.extension" ;;
        *) open "$(value item)" ;;
      esac
      ;;
    reveal) open -R "$(value item)" ;;
    copy)
      value item | openspot clipboard copy
      openspot toast Copied
      ;;
    paste) openspot clipboard copy "$(value file)" && openspot clipboard paste ;;
  esac
}

openspot_serve main "$@"
