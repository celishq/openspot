#!/bin/sh
# Each place: id, title, icon, folder under $HOME. Each is a cache its tool fills again when it needs it.
places() {
  cat <<'LIST'
xcode-builds	Xcode builds	hammer	Library/Developer/Xcode/DerivedData
ios-support	iOS device support	iphone	Library/Developer/Xcode/iOS DeviceSupport
watch-support	watchOS device support	applewatch	Library/Developer/Xcode/watchOS DeviceSupport
mac-support	macOS device support	laptopcomputer	Library/Developer/Xcode/macOS DeviceSupport
simulator-caches	Simulator caches	ipad	Library/Developer/CoreSimulator/Caches
xcode-cache	Xcode cache	hammer.circle	Library/Caches/com.apple.dt.Xcode
swiftpm	Swift package cache	swift	Library/Caches/org.swift.swiftpm
npm	npm cache	shippingbox	.npm/_cacache
yarn	Yarn cache	shippingbox	Library/Caches/Yarn
pnpm	pnpm store	shippingbox	Library/pnpm/store
bun	Bun cache	shippingbox	.bun/install/cache
homebrew	Homebrew downloads	mug	Library/Caches/Homebrew
pip	pip cache	cube	Library/Caches/pip
gradle	Gradle cache	cube.box	.gradle/caches
cocoapods	CocoaPods cache	cube.box	Library/Caches/CocoaPods
cargo	Cargo downloads	cube	.cargo/registry/cache
go-build	Go build cache	cube	Library/Caches/go-build
LIST
}

. "$OPENSPOT_SH"
keep_days=$(value setting.keep_days | tr -cd '0-9')
keep_days=${keep_days:-7}
now=$(date +%s)
# A scan and a removal hold this lock, which macOS lets go when their run ends, however it ends.
lock="$OPENSPOT_DATA/work.lock"

# Prints each folder of the list that exists, as id, title, icon and path, named as its tool calls it when Junk knows it.
targets() {
  { value setting.files; echo; } | while IFS= read -r t_path; do
    [ -n "$t_path" ] && [ -d "$t_path" ] || continue
    t_known=$(places | awk -F '\t' -v rel="${t_path#"$HOME"/}" '$4 == rel { print $1 "\t" $2 "\t" $3; exit }')
    if [ -n "$t_known" ]; then
      printf '%s\t%s\n' "$t_known" "$t_path"
    else
      printf 'extra-%s\t%s\tfolder\t%s\n' "$(printf '%s' "$t_path" | cksum | cut -d ' ' -f1)" "${t_path##*/}" "$t_path"
    fi
  done
}

# Prints each entry of a place that a removal takes: all of them, or for Xcode builds those not used in the last days.
entries() {
  find "$2" -mindepth 1 -maxdepth 1 </dev/null 2>/dev/null | while IFS= read -r n_path; do
    if [ "$1" = xcode-builds ]; then
      n_stamp=$(stat -f %m "$n_path/info.plist" 2>/dev/null || stat -f %m "$n_path")
      [ $((now - n_stamp)) -ge $((keep_days * 86400)) ] || continue
    fi
    printf '%s\n' "$n_path"
  done
}

# Prints the KB that the paths on stdin hold together.
kb_of() {
  tr '\n' '\0' | xargs -0 du -sk 2>/dev/null | awk '{ s += $1 } END { print s + 0 }'
}

short() {
  awk -v kb="$1" 'BEGIN { if (kb >= 10485760) printf "%dG", kb / 1048576; else if (kb >= 1048576) printf "%.1fG", kb / 1048576; else printf "%dM", kb / 1024 }'
}

ago() {
  awk -v s="$1" 'BEGIN { if (s < 120) print "just now"; else if (s < 7200) printf "%d min ago\n", s / 60; else if (s < 172800) printf "%d h ago\n", s / 3600; else printf "%d days ago\n", s / 86400 }'
}

# Keeps the progress of a scan or a removal, which redraws the open sheet.
progress() {
  printf '%s\n' "$1" | openspot cache set state
}

# Prints the progress of the scan or the removal that runs, or nothing when none does, as after one that was stopped.
running() {
  r_state=$(openspot cache get state)
  [ -z "$r_state" ] || lockf -ks -t 0 "$lock" true || printf '%s' "$r_state"
}

# Measures the places, unless a scan or a removal runs. The second it waits is for a read that looks at the lock.
scan() (
  lockf -s -t 1 9 || exit 0
  measure_places
) 9> "$lock"

# Measures each place, Xcode builds one project at a time, and keeps the rows found so far so the sheet fills as it goes.
measure_places() {
  s_old=$(openspot cache get scan)
  s_list=$(targets)
  s_count=$(printf '%s\n' "$s_list" | grep -c .)
  s_rows=
  s_done=0
  while IFS='	' read -r s_id s_title s_icon s_path; do
    [ -n "$s_id" ] || continue
    s_entries=$(entries "$s_id" "$s_path")
    s_total=$(printf '%s\n' "$s_entries" | grep -c .)
    if [ "$s_id" = xcode-builds ]; then
      s_i=0
      s_kb=0
      while IFS= read -r s_entry; do
        [ -n "$s_entry" ] || continue
        progress "scanning	$(awk -v d="$s_done" -v i="$s_i" -v n="$s_total" -v c="$s_count" 'BEGIN { printf "%.3f", (d + i / n) / c }')	$s_done	$s_count	$s_title	$s_entry"
        s_kb=$((s_kb + $(printf '%s\n' "$s_entry" | kb_of)))
        s_i=$((s_i + 1))
      done <<EOF
$s_entries
EOF
    else
      progress "scanning	$(awk -v d="$s_done" -v c="$s_count" 'BEGIN { printf "%.3f", d / c }')	$s_done	$s_count	$s_title	$s_path"
      s_kb=$(printf '%s\n' "$s_entries" | grep . | kb_of)
    fi
    s_done=$((s_done + 1))
    s_rows="${s_rows}row	$s_id	$s_kb	$s_total
"
    printf '%s\n' "$s_old" | rows="$s_rows" awk -F '\t' '
      BEGIN { rows = ENVIRON["rows"]; n = split(rows, r, "\n"); for (i = 1; i <= n; i++) { split(r[i], f, "\t"); if (f[2] != "") seen[f[2]] = 1 } printf "%s", rows }
      ($1 == "row" && !($2 in seen)) || $1 == "at" { print }' | openspot cache set scan
  done <<EOF
$s_list
EOF
  printf 'at\t%s\n%s' "$(date +%s)" "$s_rows" | openspot cache set scan
  progress ""
}

# Moves each entry of one place to the Trash, or removes it, logging each path, then measures what stays.
empty() {
  e_line=$(targets | awk -F '\t' -v id="$1" '$1 == id')
  [ -n "$e_line" ] || return 0
  e_path=$(printf '%s' "$e_line" | cut -f4)
  e_entries=$(entries "$1" "$e_path")
  e_total=$(printf '%s\n' "$e_entries" | grep -c .)
  e_i=0
  e_log="$OPENSPOT_DATA/removed.log"
  while IFS= read -r e_entry; do
    [ -n "$e_entry" ] || continue
    e_i=$((e_i + 1))
    progress "removing	$1	$e_i	$e_total	${e_entry##*/}"
    if ! trashes; then
      rm -rf "$e_entry" </dev/null 2>/dev/null && e_how=Removed || e_how=Failed
    else
      trash "$e_entry" </dev/null >/dev/null 2>&1 && e_how=Trashed || e_how=Failed
    fi
    printf '%s\t%s\t%s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$e_how" "$e_entry" >> "$e_log"
  done <<EOF
$e_entries
EOF
  [ "$(wc -l < "$e_log")" -gt 20000 ] && tail -n 10000 "$e_log" > "$e_log.new" && mv "$e_log.new" "$e_log"
  e_left=$(entries "$1" "$e_path")
  e_count=$(printf '%s\n' "$e_left" | grep -c .)
  e_kb=$(printf '%s\n' "$e_left" | grep . | kb_of)
  e_scan=$(openspot cache get scan)
  printf '%s\n' "$e_scan" | awk -F '\t' -v id="$1" -v kb="$e_kb" -v n="$e_count" 'BEGIN { OFS = "\t" }
    $1 == "row" && $2 == id { if (kb > 0) print "row", id, kb, n; next }
    NF { print }' | openspot cache set scan
  progress ""
}

# Prints the KB of all the measured rows.
measured_kb() {
  openspot cache get scan | awk -F '\t' '$1 == "row" { s += $3 } END { print s + 0 }'
}

# Succeeds when a removal moves to the Trash, rather than removing for good.
trashes() {
  [ "$(value setting.trash)" != false ]
}

# Prints the KB under which a cache does not show, from the setting Show caches from.
least() {
  l_kb=$(value setting.smallest | awk '{ print ($2 == "GB" ? $1 * 1048576 : $1 * 1024) }')
  printf '%s\n' "${l_kb:-1024}"
}

# Succeeds when the person unticked the cache of this id, so a removal spares it.
spared() {
  grep -Fxq "$1" "$OPENSPOT_DATA/spared" 2>/dev/null
}

# Prints the card's box, which a sheet shows too when it lists no cache and has measured or is measuring.
card_box() {
  if [ -n "$rows" ] || { [ -z "$at" ] && [ "$kind" != scanning ]; }; then b_show='hidden card:flex'; else b_show=flex; fi
  printf '\nbox=card\n'
  openspot_kv class "$b_show card:grow gap-inner small:items-center small:justify-center wide:flex-row wide:items-center strip:flex-row strip:items-center"
}

# Prints the ring of the card: its words, and either the caches as parts or one fraction in one colour.
ring() {
  printf '\nnumber=ring\nparent=card\nclass=hidden small:flex wide:flex strip:flex aspect-square small:h-full wide:h-full strip:h-full shrink-0\nvariant=ring\n'
  openspot_kv display "$1"
  measure ring "$2" "$3" 4
}

# Prints the words beside the ring: a title and a line, with a short title for a wide or a strip card when one is given.
words() {
  printf '\nbox=words\nparent=card\nclass=small:hidden card:grow gap-inner justify-center\n'
  if [ -n "${3-}" ]; then
    printf '\ntext=brief\nparent=words\nclass=hidden wide:flex strip:flex font-title font-semibold truncate\n'
    openspot_kv value "$3"
    printf '\ntext=head\nparent=words\nclass=wide:hidden strip:hidden font-title font-semibold truncate\n'
  else
    printf '\ntext=head\nparent=words\nclass=font-title font-semibold truncate\n'
  fi
  openspot_kv value "$1"
  printf '\ntext=detail\nparent=words\nclass=font-detail text-secondary truncate\n'
  openspot_kv value "$2"
}

# Prints the bar under the words, of the caches as parts or of one fraction in one colour.
bar() {
  printf '\nnumber=bar\nparent=words\nclass=hidden strip:flex square:flex large:flex h-2\nvariant=bar\ndisplay=\n'
  measure bar "$1" "$2" 4
}

# Prints the biggest caches as rows of a list, faded while Junk works.
caches() {
  [ -n "$rows" ] || return 0
  printf '\nnumber=caches\nparent=words\nvariant=list\n'
  openspot_kv class "hidden square:flex large:flex${1-}"
  measure caches parts "" 3
}

# Prints the value of a ring, a bar or a list named by $1: the biggest caches as parts, each in its colour, or the fraction $2 of 1 in the colour $3.
measure() {
  if [ "$2" = parts ]; then
    printf 'max=%s\n' "$total"
    printf '%s\n' "$rows" | head -n "$4" | awk 'BEGIN { split("accent warn good", c, " ") } NF { print (NR in c ? c[NR] : "-") "\t" $0 }' | while IFS='	' read -r m_paint m_kb m_id m_title m_icon m_path m_n; do
      printf '\n'
      openspot_kv number "$1-$m_id"
      openspot_kv parent "$1"
      openspot_kv title "$m_title"
      openspot_kv value "$m_kb"
      openspot_kv display "$(openspot_size "$m_kb")"
      [ -z "$kind" ] && [ "$m_paint" != - ] && openspot_kv color "$m_paint"
    done
  else
    printf 'value=%s\nmax=1\n' "$2"
    [ -n "$3" ] && openspot_kv color "$3"
  fi
  return 0
}

card_new() {
  card_box
  ring "–" 0 ""
  words "Not measured" "Open to measure"
}

card_scanning() {
  card_box
  ring "$percent" "${fraction:-0}" accent
  words "Scanning $percent" "${scanning_what:-Your caches}" Scanning
  bar "${fraction:-0}" accent
  caches ' opacity-50'
}

card_removing() {
  r_done=$(printf '%s' "$state" | cut -f3)
  r_all=$(printf '%s' "$state" | cut -f4)
  r_part=$(awk -v d="$r_done" -v n="$r_all" 'BEGIN { printf "%.3f", (n > 0 ? (d - 1) / n : 0) }')
  card_box
  ring "$(awk -v f="$r_part" 'BEGIN { printf "%d%%", f * 100 }')" "$r_part" warn
  words Removing "$(targets | awk -F '\t' -v id="$(printf '%s' "$state" | cut -f2)" '$1 == id { print $2 }') · $r_done of $r_all"
  bar "$r_part" warn
  caches ' opacity-50'
}

card_busy() {
  card_box
  ring "$(short "$total")" parts ""
  words "$(openspot_size "$total")" "to free · $(ago $((now - at)))"
  bar parts ""
  caches
}

card_clean() {
  card_box
  ring "✓" 1 good
  words "All clean" "Measured $(ago $((now - at)))"
}

# Removes each ticked cache, once the scan or the removal before it ends.
remove_ticked() (
  lockf 9
  a_before=$(measured_kb)
  a_ids=$(openspot cache get scan | awk -F '\t' -v least="$(least)" '$1 == "row" && $3 >= least { print $2 }')
  for a_id in $a_ids; do spared "$a_id" || empty "$a_id"; done
  finish $((a_before - $(measured_kb)))
) 9> "$lock"

finish() {
  trashes && f_verb="Moved to the Trash:" || f_verb=Freed
  openspot notify --icon trash "$f_verb $(openspot_size "$1")." </dev/null
}

case "$1" in
  show)
    kept=$(openspot cache get scan)
    state=$(running)
    kind=$(printf '%s' "$state" | cut -f1)
    fraction=$(printf '%s' "$state" | cut -f2)
    at=$(printf '%s\n' "$kept" | awk -F '\t' '$1 == "at" { print $2 }')
    rows=$(targets | kept="$kept" spared="$(cat "$OPENSPOT_DATA/spared" 2>/dev/null)" awk -F '\t' -v least="$(least)" 'BEGIN {
        OFS = "\t"; n = split(ENVIRON["kept"], k, "\n")
        for (i = 1; i <= n; i++) { split(k[i], f, "\t"); if (f[1] == "row" && f[3] >= least) { kb[f[2]] = f[3]; c[f[2]] = f[4] } }
        n = split(ENVIRON["spared"], p, "\n"); for (i = 1; i <= n; i++) spare[p[i]] = 1
      }
      $1 in kb { print kb[$1], $1, $2, $3, $4, c[$1], ($1 in spare ? "false" : "true") }' | sort -t '	' -k1,1nr)
    total=$(printf '%s\n' "$rows" | awk -F '\t' '{ s += $1 } END { print s + 0 }')
    percent=$(awk -v f="${fraction:-0}" 'BEGIN { printf "%d%%", f * 100 }')
    scan_entry=$(printf '%s' "$state" | cut -f6)
    if [ "$(printf '%s' "$state" | cut -f5)" = "Xcode builds" ]; then
      scanning_what="Xcode builds · ${scan_entry##*/}"
    else
      scanning_what=$(openspot_tilde "$scan_entry")
    fi

    printf 'frame=\nclass=gap-inner wide:px-3 square:px-3\n'
    if [ "$kind" = scanning ]; then
      openspot_kv detail "Scanning $scanning_what"
      printf 'progress=%s\n' "$fraction"
    elif [ -n "$at" ]; then
      openspot_kv detail "Measured $(ago $((now - at)))"
    fi

    if [ "$kind" = scanning ]; then
      card_scanning
    elif [ "$kind" = removing ]; then
      card_removing
    elif [ -z "$at" ]; then
      card_new
    elif [ "$total" -gt 0 ]; then
      card_busy
    else
      card_clean
    fi

    [ -n "$rows" ] && printf '\nbox=list\nrole=list\nrecents=false\nclass=card:hidden\n'
    if [ -n "$rows" ] && [ "$kind" = scanning ]; then
      printf '\nitem=scanning\nparent=list\npin=top\nicon=hourglass\nhides=press\n'
      openspot_kv title "Scanning $scanning_what"
      openspot_kv detail "$percent · cache $(($(printf '%s' "$state" | cut -f3) + 1)) of $(printf '%s' "$state" | cut -f4)"
    fi
    trashes && verb="Move to Trash" || verb=Delete
    printf '%s\n' "$rows" | while IFS='	' read -r r_kb r_id r_title r_icon r_path r_n r_tick; do
      [ -n "$r_id" ] || continue
      printf '\n'
      openspot_kv item "$r_id"
      printf 'parent=list\n'
      if [ "$r_tick" = true ]; then printf 'checked=true\n'; else printf 'checked=false\n'; fi
      openspot_kv title "$r_title"
      if [ "$kind" = removing ] && [ "$(printf '%s' "$state" | cut -f2)" = "$r_id" ]; then
        openspot_kv detail "Removing $(printf '%s' "$state" | cut -f3) of $(printf '%s' "$state" | cut -f4) · $(printf '%s' "$state" | cut -f5)"
      else
        openspot_kv detail "$(openspot_size "$r_kb") · $(openspot_tilde "$r_path")"
      fi
      openspot_kv icon "$r_icon"
      openspot_kv data.path "$r_path"
      printf 'close=false\n\nbutton=press\n'
      openspot_kv parent "$r_id"
      if [ "$r_tick" = true ]; then printf 'title=Keep\n'; else openspot_kv title "$verb"; fi
    done
    if [ -n "$rows" ]; then
      printf '\nbutton=press\ntitle=Keep\nscope=item\n'
      read -r c_n c_kb <<EOF
$(printf '%s\n' "$rows" | awk -F '\t' '$7 == "true" { n++; s += $1 } END { print n + 0, s + 0 }')
EOF
      c_title=
      if [ "$c_n" -gt 0 ]; then
        if trashes; then c_title="Move $c_n to Trash · $(openspot_size "$c_kb")"; else c_title="Delete $c_n · $(openspot_size "$c_kb")"; fi
      fi
      openspot_foot remove "$c_title" keep "Keep all" Removing
      printf '\nbutton=reveal\ntitle=Show in Finder\nicon=folder\nscope=item\nshortcut=cmd+o\n'
    fi
    if [ "$kind" != scanning ] && [ -z "$at" ]; then
      printf '\nbox=list\nrole=list\nrecents=false\nclass=card:hidden\n\nitem=measure\nparent=list\ntitle=Measure your caches\nicon=arrow.clockwise\nclose=false\nwait=Measuring\n'
    fi
    printf '\nbutton=rescan\ntitle=Measure again\nicon=arrow.clockwise\nscope=spot\nshortcut=cmd+r\nwait=Measuring\nclose=false\n'
    printf '\nbutton=log\ntitle=Show what was removed\nicon=list.bullet.rectangle\nscope=spot\nshortcut=cmd+l\n'
    ;;
  press)
    p_id=$(value openspot.item)
    [ "$p_id" = measure ] && { scan; exit 0; }
    openspot_toggle "$OPENSPOT_DATA/spared" "$p_id"
    ;;
  remove)
    remove_ticked
    ;;
  keep)
    openspot route close </dev/null
    ;;
  reveal)
    open "$(value openspot.item.data.path)" </dev/null
    ;;
  log)
    touch "$OPENSPOT_DATA/removed.log"
    open "$OPENSPOT_DATA/removed.log" </dev/null
    ;;
  rescan)
    scan
    ;;
  openspot.cache.scan)
    last=$(openspot cache get scan | awk -F '\t' '$1 == "at" { print $2 }')
    case "$(value setting.rescan)" in
      Week) due=604800 ;;
      Day) due=86400 ;;
      *) due= ;;
    esac
    if [ -z "$due" ] || { [ -n "$last" ] && [ $((now - last)) -lt "$due" ]; }; then
      openspot cache get scan | openspot cache set scan
    else
      scan
    fi
    ;;
esac
