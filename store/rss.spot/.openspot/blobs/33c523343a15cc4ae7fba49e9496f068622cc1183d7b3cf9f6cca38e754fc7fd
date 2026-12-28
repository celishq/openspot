#!/bin/sh
. "$OPENSPOT_SH"
here=$(dirname "$0")
read="$OPENSPOT_DATA/read"
found="$OPENSPOT_DATA/found"
bad="This link is not an RSS or Atom feed."

# Prints the link of each feed, one a line, since a link may hold a comma.
feeds() {
  { if [ -n "${chosen-}" ]; then echo "$chosen"; else value setting.feeds; echo; fi; } | sed '/^$/d'
}

epoch() {
  iso=$(printf '%s' "$1" | sed -E 's/Z$/+0000/; s/([+-][0-9]{2}):([0-9]{2})$/\1\2/; s/\.[0-9]+//')
  date -j -f '%a, %d %b %Y %H:%M:%S %z' "$1" +%s 2>/dev/null ||
    date -j -f '%a, %d %b %Y %H:%M:%S %Z' "$1" +%s 2>/dev/null ||
    date -j -f '%Y-%m-%dT%H:%M:%S%z' "$iso" +%s 2>/dev/null ||
    echo 0
}

# Reads each feed into the cache, newest first. Posts with no date come last, in the order of their feed. It keeps why
# each feed that failed did, as its link and the reason, and writes that only when it changed, since a write asks for the
# list again.
gather() {
  gathered=$(mktemp)
  page=$(mktemp)
  said=$(mktemp)
  faults=$(mktemp)
  feeds | while read -r url; do
    if ! curl -fsSL -m 15 -A 'Mozilla/5.0 (Macintosh) Openspot' "$url" > "$page" 2> "$said"; then
      fault=$(sed -n '1{s/^curl: ([0-9]*) //;p;}' "$said" | tr '\t' ' ')
      printf '%s\t%s\n' "$url" "${fault:-The site gave no answer.}" >> "$faults"
      continue
    fi
    if ! xsltproc "$here/items.xsl" "$page" > "$said" 2>/dev/null; then
      printf '%s\t%s\n' "$url" "$bad" >> "$faults"
      continue
    fi
    cat "$said" |
      sed -e 's/<[^>]*>/ /g' -e 's/  */ /g' -e 's/&nbsp;/ /g' -e 's/&amp;/\&/g' -e 's/&lt;/</g' -e 's/&gt;/>/g' -e 's/&quot;/"/g' -e "s/&#39;/'/g" |
      awk -F '\t' -v OFS='\t' '{ for (i = 1; i <= 5; i++) { gsub(/^ +| +$/, "", $i); if ($i == "") $i = "-" }; print }' |
      while IFS="$(printf '\t')" read -r feed title link date summary; do
        [ "$link" != - ] || continue
        [ "$title" != - ] || title=$link
        [ "$summary" != - ] || summary=
        printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$(epoch "$date")" "$feed" "$title" "$link" "$summary" "$url"
      done
  done | sort -s -t "$(printf '\t')" -k1,1nr | dated > "$gathered"
  if [ -s "$gathered" ] || [ -z "$(feeds)" ]; then
    openspot cache set items < "$gathered"
  fi
  [ "$(openspot cache get faults)" = "$(cat "$faults")" ] || openspot cache set faults < "$faults"
  rm -f "$gathered" "$page" "$said" "$faults"
}

# Prints the first 100 posts of stdin, with the link of the feed replaced by when a post with no date was found. The posts
# of the first read of a feed have no such time, since they can be of any age.
dated() {
  mkdir -p "$OPENSPOT_DATA"
  touch "$found"
  finds=$(mktemp)
  FEEDS=$(feeds) awk -F '\t' -v OFS='\t' -v now="$(date +%s)" -v finds="$finds" '
    BEGIN { count = split(ENVIRON["FEEDS"], list, "\n"); for (i = 1; i <= count; i++) chosen[list[i]] = 1 }
    !stdin { known[$1] = 1; at[$1 FS $2] = $3; old[++olds] = $0; next }
    {
      feed = $6
      $6 = 0
      if ($1 == 0) {
        key = feed FS $4
        if (!(key in at)) at[key] = feed in known ? now : 0
        $6 = at[key]
        fresh[feed] = 1
        print feed, $4, $6 > finds
      }
      if (++n <= 100) print
    }
    END { for (i = 1; i <= olds; i++) { split(old[i], part, FS); if (part[1] in chosen && !(part[1] in fresh)) print old[i] > finds } }
  ' "$found" stdin=1 -
  openspot_keep "$found" < "$finds"
  rm -f "$finds"
}

# Keeps the links of stdin as read. It keeps the last 1000, and those that still show count as the last.
mark_read() {
  mkdir -p "$OPENSPOT_DATA"
  touch "$read"
  marked=$(mktemp)
  cat "$read" - > "$marked"
  openspot cache get items | cut -f 4 | awk '
    !marks { shown[$0] = 1; next }
    seen[$0]++ { next }
    $0 in shown { last[++n] = $0; next }
    { print }
    END { for (i = 1; i <= n; i++) print last[i] }
  ' - marks=1 "$marked" | tail -n 1000 | openspot_keep "$read"
  rm -f "$marked"
}

form() {
  printf 'form=new\ntitle=New feed\n'
  [ -z "$2" ] || openspot_kv error "$2"
  printf '\nfield=url\ntitle=Link\nplaceholder=https://example.com/feed.xml\nrequired=true\n'
  openspot_kv value "$1"
}

# Prints the list, which ends with the button that marks each post as read while one is unread.
items() {
  mkdir -p "$OPENSPOT_DATA"
  touch "$read"
  printf 'frame=\nclass=gap-inner\n'
  if [ -z "$(feeds)" ]; then
    printf 'detail=No feeds yet\n'
    list
    return
  fi
  openspot cache get items | LIST=$(list) FAULTS=$(openspot cache get faults) awk -F '\t' -v now="$(date +%s)" -v zone="$(date +%z)" '
    BEGIN {
      split("Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec", months, " ")
      offset = (substr(zone, 2, 2) * 3600 + substr(zone, 4, 2) * 60) * (zone ~ /^-/ ? -1 : 1)
      day(now)
      this_year = year
    }
    function esc(s) { gsub(/\\/, "\\\\", s); return s }
    function day(t,  z, era, doe, yoe, doy, mp) {
      z = int((t + offset) / 86400) + 719468
      era = int(z / 146097)
      doe = z - era * 146097
      yoe = int((doe - int(doe / 1460) + int(doe / 36524) - int(doe / 146096)) / 365)
      doy = doe - (365 * yoe + int(yoe / 4) - int(yoe / 100))
      mp = int((5 * doy + 2) / 153)
      month = mp < 10 ? mp + 3 : mp - 9
      year = yoe + era * 400 + (month <= 2)
      return months[month] " " (year == this_year ? doy - int((153 * mp + 2) / 5) + 1 : year)
    }
    function when(t, found,  d) {
      if (t <= 0) return (found > 0) ? "Found " day(found) : ""
      d = now - t
      if (d < 60) return "now"
      if (d < 3600) return int(d / 60) "m ago"
      if (d < 86400) return int(d / 3600) "h ago"
      if (d < 604800) return int(d / 86400) "d ago"
      return day(t)
    }
    !posts { read[$0] = 1; next }
    $4 != "" { row[++n] = $0; if (!($4 in read)) unread++ }
    END {
      failed = split(ENVIRON["FAULTS"], faults, "\n")
      printf "detail=%s\n%s\n", (n == 0) ? (failed ? "No posts" : "Gathering feeds") : unread ? unread " unread" : "All read", ENVIRON["LIST"]
      if (n == 0 && !failed) printf "\nitem=wait\nparent=list\ntitle=Gathering feeds\ndetail=The posts show once they come\nicon=arrow.clockwise\nclose=false\n"
      for (i = 1; i <= n; i++) {
        split(row[i], post, FS)
        date = when(post[1], post[6])
        line = esc(post[2]) (date != "" ? " · " date : "")
        printf "\nitem=i%d\nparent=list\ntitle=%s\ndetail=%s\nicon=dot.radiowaves.up.forward\nurl=%s\ndata.link=%s\n", i, esc(post[3]), line, esc(post[4]), esc(post[4])
        if (!(post[4] in read)) print "color=accent"
        if (i == 1) print "selected=true"
        printf "\nbox=i%d-peek\nrole=peek\nparent=i%d\nclass=flex-col gap-inner\n", i, i
        printf "\ntext=i%d-head\nparent=i%d-peek\nclass=font-title\nvalue=%s\n", i, i, esc(post[3])
        printf "\ntext=i%d-head-meta\nparent=i%d-peek\nclass=font-detail text-secondary\nvalue=%s\n", i, i, line
        if (post[5] != "") printf "\ntext=i%d-body\nparent=i%d-peek\nclass=line-clamp-12\nvalue=%s\n", i, i, esc(post[5])
      }
      for (i = 1; i <= failed; i++) {
        split(faults[i], fault, FS)
        host = fault[1]
        sub(/^[a-zA-Z][a-zA-Z0-9+.-]*:\/\//, "", host)
        sub(/[\/?#].*/, "", host)
        printf "\nitem=fault%d\nparent=list\ntitle=Can’t read %s\ndetail=%s\nicon=exclamationmark.triangle\nclose=false\n", i, esc(host), esc(fault[2])
      }
      if (unread) printf "\nbox=foot\nclass=card:hidden gap-inner pt-4\n\nbutton=read-all\nparent=foot\ntitle=Mark %s as read\nshortcut=cmd+return\nconfirm=Marking all as read.\nclose=false\n", (unread == 1) ? "1" : "all " unread
    }' "$read" posts=1 -
}

list() {
  printf '\nbox=list\nrole=list\nrecents=false\nnew=new\nclass=card:hidden\n'
  printf '\nbutton=new\ntitle=New feed\nshortcut=cmd+n\nscope=spot\nclose=false\nplaceholder=Feed link to add\n'
}

link() {
  value input.url | sed 's/^[[:space:]]*//; s/[[:space:]]*$//' | sed -E '/^$/d; /^[a-zA-Z][a-zA-Z0-9+.-]*:/!s|^|https://|'
}

is_feed() {
  root=$(curl -fsSL -m 15 -A 'Mozilla/5.0 (Macintosh) Openspot' "$1" 2>/dev/null | xmllint --xpath 'local-name(/*)' - 2>/dev/null)
  case "$root" in rss | feed | RDF) ;; *) return 1 ;; esac
}

keep_feed() {
  all=$( (feeds; echo "$1") | awk '!seen[$0]++')
  openspot setting set feeds "$all"
  chosen=$all
  gather
}

route=$(value openspot.route)

case "$1" in
  show)
    if [ "$route" = new ]; then
      form "" ""
    else
      items
    fi
    ;;
  press)
    url=$(value openspot.item.data.link)
    [ -n "$url" ] || exit 0
    open "$url" && printf '%s\n' "$url" | mark_read
    ;;
  read-all) openspot cache get items | cut -f 4 | mark_read ;;
  new)
    url=$(link)
    # Asks on a page of its own, until its form or the search gives a link.
    if [ -z "$url" ] && [ -z "$route" ]; then
      openspot route push new --title "New feed"
      exit 0
    fi
    if [ -z "$url" ] || ! is_feed "$url"; then
      form "$url" "$bad"
      exit 0
    fi
    keep_feed "$url"
    [ -z "$route" ] || openspot route back
    ;;
  add)
    url=$(link)
    if ! is_feed "$url"; then
      echo "$bad" >&2
      exit 1
    fi
    keep_feed "$url"
    openspot notify "Added the feed"
    ;;
  openspot.cache.items) gather ;;
esac
