#!/bin/sh
. "$OPENSPOT_SH"
here=$(dirname "$0")

feeds() {
  { if [ -n "${chosen-}" ]; then echo "$chosen"; else value setting.feeds; echo; fi; } | tr ' ,' '\n\n' | sed '/^$/d'
}

epoch() {
  iso=$(printf '%s' "$1" | sed -E 's/Z$/+0000/; s/([+-][0-9]{2}):([0-9]{2})$/\1\2/; s/\.[0-9]+//')
  date -j -f '%a, %d %b %Y %H:%M:%S %z' "$1" +%s 2>/dev/null ||
    date -j -f '%a, %d %b %Y %H:%M:%S %Z' "$1" +%s 2>/dev/null ||
    date -j -f '%Y-%m-%dT%H:%M:%S%z' "$iso" +%s 2>/dev/null ||
    echo 0
}

gather() {
  gathered=$(mktemp)
  feeds | while read -r url; do
    curl -fsSL -m 15 -A 'Mozilla/5.0 (Macintosh) Openspot' "$url" 2>/dev/null |
      xsltproc "$here/items.xsl" - 2>/dev/null |
      sed -e 's/<[^>]*>/ /g' -e 's/  */ /g' -e 's/&nbsp;/ /g' -e 's/&amp;/\&/g' -e 's/&lt;/</g' -e 's/&gt;/>/g' -e 's/&quot;/"/g' -e "s/&#39;/'/g" |
      awk -F '\t' -v OFS='\t' '{ for (i = 1; i <= 5; i++) { gsub(/^ +| +$/, "", $i); if ($i == "") $i = "-" }; print }' |
      while IFS="$(printf '\t')" read -r feed title link date summary; do
        [ "$link" != - ] || continue
        [ "$title" != - ] || title=$link
        [ "$summary" != - ] || summary=
        printf '%s\t%s\t%s\t%s\t%s\n' "$(epoch "$date")" "$feed" "$title" "$link" "$summary"
      done
  done | sort -t "$(printf '\t')" -k1,1nr | head -n 100 > "$gathered"
  if [ -s "$gathered" ] || [ -z "$(feeds)" ]; then
    openspot cache set items < "$gathered"
  fi
  rm -f "$gathered"
}

form() {
  printf 'form=follow\ntitle=New feed\n'
  [ -z "$2" ] || openspot_kv error "$2"
  printf '\nfield=url\ntitle=Link\nplaceholder=https://example.com/feed.xml\nrequired=true\n'
  openspot_kv value "$1"
}

add_row() {
  printf 'item=add\ntitle=Add feed\nicon=plus.circle.fill\npin=top\naction=route push new --title "New feed"\n'
  [ -z "$1" ] || printf 'detail=%s\n' "$1"
  echo
}

items() {
  if [ -z "$(feeds)" ]; then
    printf 'frame=\ndetail=No feeds yet\n\n'
    add_row "Press Return, then paste a feed link"
    return
  fi
  openspot cache get items | ADD=$(add_row) awk -F '\t' -v now="$(date +%s)" '
    BEGIN { add = ENVIRON["ADD"] }
    function esc(s) { gsub(/\\/, "\\\\", s); return s }
    function ago(t,  d) {
      if (t <= 0) return ""
      d = now - t
      if (d < 3600) return int(d / 60) "m ago"
      if (d < 86400) return int(d / 3600) "h ago"
      return int(d / 86400) "d ago"
    }
    $4 != "" {
      n++
      if (n == 1) printf "frame=\ndetail=%s\n\n%s\n\n", esc($3), add
      when = ago($1)
      line = esc($2) (when != "" ? " · " when : "")
      printf "item=i%d\ntitle=%s\ndetail=%s\nicon=dot.radiowaves.up.forward\nurl=%s\ndata.link=%s\n\n", n, esc($3), line, esc($4), esc($4)
      printf "box=i%d-peek\nrole=peek\nparent=i%d\nclass=flex-col gap-inner\n\n", n, n
      printf "text=i%d-head\nparent=i%d-peek\nclass=font-title\nvalue=%s\n\n", n, n, esc($3)
      printf "text=i%d-head-meta\nparent=i%d-peek\nclass=font-detail text-secondary\nvalue=%s\n\n", n, n, line
      if ($5 != "") printf "text=i%d-body\nparent=i%d-peek\nclass=line-clamp-12\nvalue=%s\n\n", n, n, esc($5)
    }
    END { if (n == 0) printf "frame=\ndetail=Gathering feeds\n\n%s\n\nitem=wait\ntitle=Gathering feeds\ndetail=The items show once they come\nicon=arrow.clockwise\nclose=false\n", add }'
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

bad="This link is not an RSS or Atom feed."
route=$(value openspot.route)

case "$1" in
  show)
    if [ "$route" = new ]; then
      form "" ""
    else
      items
    fi
    ;;
  press) open "$(value openspot.item.data.link)" ;;
  follow)
    url=$(link)
    if [ -z "$url" ] || ! is_feed "$url"; then
      form "$url" "$bad"
      exit 0
    fi
    keep_feed "$url"
    openspot route back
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
