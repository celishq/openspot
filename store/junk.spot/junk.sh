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

# Prints each folder of the list that exists, as id, title, icon and path, named as its tool calls it when Junk knows it.
targets() {
  { value setting.writes; echo; } | while IFS= read -r t_path; do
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

size() {
  awk -v kb="$1" 'BEGIN { if (kb >= 1048576) printf "%.1f GB", kb / 1048576; else if (kb >= 1024) printf "%d MB", kb / 1024; else printf "%d KB", kb }'
}

short() {
  awk -v kb="$1" 'BEGIN { if (kb >= 10485760) printf "%dG", kb / 1048576; else if (kb >= 1048576) printf "%.1fG", kb / 1048576; else printf "%dM", kb / 1024 }'
}

ago() {
  awk -v s="$1" 'BEGIN { if (s < 120) print "just now"; else if (s < 7200) printf "%d min ago\n", s / 60; else if (s < 172800) printf "%d h ago\n", s / 3600; else printf "%d days ago\n", s / 86400 }'
}

tilde() {
  printf '%s' "$1" | sed "s|^$HOME|~|"
}

# Keeps the progress of a scan or a removal, which redraws the open sheet.
progress() {
  printf '%s\n' "$1" | openspot cache set state
}

# Measures each place, Xcode builds one project at a time, and keeps the rows found so far so the sheet fills as it goes.
scan() {
  lock="$OPENSPOT_DATA/scan.lock"
  find "$lock" -maxdepth 0 -mmin +60 -exec rmdir {} \; 2>/dev/null
  mkdir "$lock" 2>/dev/null || return 0
  trap 'rmdir "$lock" 2>/dev/null' EXIT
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
    if [ "$(value setting.trash)" = false ]; then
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

# Prints the KB of the kept rows: of one place, or of all.
kept_kb() {
  openspot cache get scan | awk -F '\t' -v id="$1" '$1 == "row" && (id == "" || $2 == id) { s += $3 } END { print s + 0 }'
}

finish() {
  [ "$(value setting.trash)" = false ] && f_verb=Freed || f_verb="Moved to the Trash:"
  openspot toast --icon trash "$f_verb $(size "$1")." </dev/null
}

case "$1" in
  show)
    kept=$(openspot cache get scan)
    state=$(openspot cache get state)
    kind=$(printf '%s' "$state" | cut -f1)
    fraction=$(printf '%s' "$state" | cut -f2)
    least=$(value setting.smallest | awk '{ print ($2 == "GB" ? $1 * 1048576 : $1 * 1024) }')
    at=$(printf '%s\n' "$kept" | awk -F '\t' '$1 == "at" { print $2 }')
    rows=$(targets | kept="$kept" awk -F '\t' -v least="${least:-1024}" 'BEGIN {
        OFS = "\t"; n = split(ENVIRON["kept"], k, "\n")
        for (i = 1; i <= n; i++) { split(k[i], f, "\t"); if (f[1] == "row" && f[3] >= least) { kb[f[2]] = f[3]; c[f[2]] = f[4] } }
      }
      $1 in kb { print kb[$1], $1, $2, $3, $4, c[$1] }' | sort -t '	' -k1,1nr)
    total=$(printf '%s\n' "$rows" | awk -F '\t' '{ s += $1 } END { print s + 0 }')
    free=$(df -k /System/Volumes/Data | awk 'NR == 2 { print $4 }')
    percent=$(awk -v f="${fraction:-0}" 'BEGIN { printf "%d%%", f * 100 }')

    printf 'frame=\nclass=gap-part\nrecents=false\nvalue=ring\n'
    if [ "$kind" = scanning ]; then
      f_entry=$(printf '%s' "$state" | cut -f6)
      if [ "$(printf '%s' "$state" | cut -f5)" = "Xcode builds" ]; then
        openspot_kv detail "Scanning Xcode builds · ${f_entry##*/}"
      else
        openspot_kv detail "Scanning $(tilde "$f_entry")"
      fi
    elif [ -n "$at" ]; then
      openspot_kv detail "Measured $(ago $((now - at)))"
    fi

    if [ "$kind" = scanning ]; then
      printf 'progress=%s\n' "$fraction"
    fi

    if [ -n "$rows" ] || { [ "$kind" != scanning ] && [ -z "$at" ]; }; then
      c_show='hidden card:flex'
    else
      c_show='flex'
    fi
    c_bar=
    c_brief=
    if [ "$kind" != scanning ] && [ -z "$at" ]; then
      c_title="Not measured"; c_detail="Open to measure"; c_ring=0; c_max=1; c_shown="–"; c_color=
    elif [ "$kind" = scanning ]; then
      c_title="Scanning $percent"; c_brief=Scanning; c_ring=${fraction:-0}; c_max=1; c_shown=$percent; c_color=accent; c_bar=$c_ring
      scan_entry=$(printf '%s' "$state" | cut -f6)
      if [ "$(printf '%s' "$state" | cut -f5)" = "Xcode builds" ]; then
        c_detail="Xcode builds · ${scan_entry##*/}"
      elif [ -n "$scan_entry" ]; then
        c_detail=$(tilde "$scan_entry")
      else
        c_detail="Your caches"
      fi
    elif [ "$kind" = removing ]; then
      r_done=$(printf '%s' "$state" | cut -f3)
      r_all=$(printf '%s' "$state" | cut -f4)
      c_ring=$(awk -v d="$r_done" -v n="$r_all" 'BEGIN { printf "%.3f", n > 0 ? (d - 1) / n : 0 }')
      c_title="Removing"; c_max=1; c_shown=$(awk -v f="$c_ring" 'BEGIN { printf "%d%%", f * 100 }'); c_color=warn; c_bar=$c_ring
      c_detail="$(targets | awk -F '\t' -v id="$(printf '%s' "$state" | cut -f2)" '$1 == id { print $2 }') · $r_done of $r_all"
    elif [ "$total" -gt 0 ]; then
      c_title=$(size "$total"); c_detail="to free · $(ago $((now - at)))"; c_shown=$(short "$total"); c_max=$total
      c_ring=$(printf '%s\n' "$rows" | head -n 4 | cut -f1 | paste -sd , -)
      c_color=$(printf '%s\n' "$rows" | head -n 4 | awk 'BEGIN { split("accent #ff9f0a #30b0c7 #8e8e93", c, " ") } { printf "%s%s", (NR > 1 ? "," : ""), c[NR] }')
      c_bar=$c_ring
    else
      c_title="All clean"; c_detail="Measured $(ago $((now - at)))"; c_ring=1; c_max=1; c_shown="✓"; c_color=good
    fi

    printf '\nbox=card\n'
    openspot_kv class "$c_show card:grow gap-part small:items-center small:justify-center wide:flex-row wide:items-center strip:flex-row strip:items-center"
    printf '\nnumber=ring\nparent=card\nclass=hidden small:flex wide:flex strip:flex aspect-square small:h-full wide:h-full strip:h-full shrink-0\ntype=ring\n'
    openspot_kv value "$c_ring"
    [ -n "$c_max" ] && openspot_kv max "$c_max"
    openspot_kv display "$c_shown"
    [ -n "$c_color" ] && openspot_kv color "$c_color"
    printf '\nbox=words\nparent=card\nclass=small:hidden grow gap-part justify-center\n'
    if [ -n "$c_brief" ]; then
      printf '\ntext=brief\nparent=words\nclass=hidden wide:flex strip:flex font-title font-semibold truncate\n'
      openspot_kv title "$c_brief"
      openspot_kv detail "$c_detail"
      printf '\ntext=head\nparent=words\nclass=wide:hidden strip:hidden font-title font-semibold truncate\n'
    else
      printf '\ntext=head\nparent=words\nclass=font-title font-semibold truncate\n'
    fi
    openspot_kv title "$c_title"
    openspot_kv detail "$c_detail"
    if [ -n "$c_bar" ]; then
      printf '\nnumber=bar\nparent=words\nclass=hidden strip:flex square:flex large:flex h-2\ntype=bar\ndisplay=\n'
      openspot_kv value "$c_bar"
      [ -n "$c_max" ] && openspot_kv max "$c_max"
      [ -n "$c_color" ] && openspot_kv color "$c_color"
    fi
    if [ "$kind" = scanning ] || [ "$kind" = removing ]; then c_fade=' opacity-50'; else c_fade=; fi
    printf '%s\n' "$rows" | head -n 3 | awk 'BEGIN { split("accent #ff9f0a #30b0c7", c, " ") } NF { print c[NR] "\t" $0 }' | while IFS='	' read -r c_paint c_kb c_id c_title c_icon c_path c_n; do
      printf '\n'
      openspot_kv box "c-$c_id"
      printf 'parent=words\n'
      openspot_kv class "hidden square:flex large:flex flex-row justify-between gap-part font-detail$c_fade"
      printf '\n'
      openspot_kv text "c-$c_id-name"
      openspot_kv parent "c-$c_id"
      printf 'class=truncate\n'
      openspot_kv title "$c_title"
      [ -z "$kind" ] && openspot_kv color "$c_paint"
      printf '\n'
      openspot_kv text "c-$c_id-size"
      openspot_kv parent "c-$c_id"
      printf 'class=text-secondary shrink-0 tabular-nums\n'
      openspot_kv title "$(size "$c_kb")"
    done

    [ -n "$rows" ] && printf '\nitems=list\nclass=card:hidden\n'
    if [ -n "$rows" ] && [ "$kind" = scanning ]; then
      scan_entry=$(printf '%s' "$state" | cut -f6)
      printf '\nitem=scanning\nparent=list\npin=top\nicon=hourglass\nhides=press\n'
      if [ "$(printf '%s' "$state" | cut -f5)" = "Xcode builds" ]; then
        openspot_kv title "Scanning Xcode builds · ${scan_entry##*/}"
      else
        openspot_kv title "Scanning $(tilde "$scan_entry")"
      fi
      openspot_kv detail "$percent · cache $(($(printf '%s' "$state" | cut -f3) + 1)) of $(printf '%s' "$state" | cut -f4)"
    fi
    printf '%s\n' "$rows" | while IFS='	' read -r r_kb r_id r_title r_icon r_path r_n; do
      [ -n "$r_id" ] || continue
      printf '\n'
      openspot_kv item "$r_id"
      printf 'parent=list\n'
      openspot_kv title "$r_title"
      if [ "$kind" = removing ] && [ "$(printf '%s' "$state" | cut -f2)" = "$r_id" ]; then
        openspot_kv detail "Removing $(printf '%s' "$state" | cut -f3) of $(printf '%s' "$state" | cut -f4) · $(printf '%s' "$state" | cut -f5)"
      else
        openspot_kv detail "$(size "$r_kb") · $(tilde "$r_path")"
      fi
      openspot_kv icon "$r_icon"
      openspot_kv path "$r_path"
      printf 'close=false\n'
    done
    if [ -n "$rows" ]; then
      printf '\nbutton=press\ntitle=Remove\nscope=item\nconfirm=Press again to remove it\nwait=Removing\n'
      printf '\nbutton=all\ntitle=Remove all junk\nicon=trash\nscope=spot\nshortcut=cmd+shift+backspace\nconfirm=Press again to remove every cache in the list\nwait=Removing\nclose=false\n'
      printf '\nbutton=reveal\ntitle=Show in Finder\nicon=folder\nscope=item\nshortcut=cmd+o\n'
    fi
    if [ "$kind" != scanning ] && [ -z "$at" ]; then
      printf '\nitems=list\nclass=card:hidden\n\nitem=measure\nparent=list\ntitle=Measure your caches\nicon=arrow.clockwise\nclose=false\nwait=Measuring\n'
    fi
    printf '\nbutton=rescan\ntitle=Measure again\nicon=arrow.clockwise\nscope=spot\nshortcut=cmd+r\nwait=Measuring\nclose=false\n'
    printf '\nbutton=log\ntitle=Show what was removed\nicon=list.bullet.rectangle\nscope=spot\nshortcut=cmd+l\n'
    ;;
  press)
    p_id=$(value item)
    [ "$p_id" = measure ] && { scan; exit 0; }
    p_before=$(kept_kb "$p_id")
    empty "$p_id"
    finish $((p_before - $(kept_kb "$p_id")))
    ;;
  all)
    a_before=$(kept_kb)
    a_least=$(value setting.smallest | awk '{ print ($2 == "GB" ? $1 * 1048576 : $1 * 1024) }')
    a_ids=$(openspot cache get scan | awk -F '\t' -v least="${a_least:-1024}" '$1 == "row" && $3 >= least { print $2 }')
    for a_id in $a_ids; do empty "$a_id"; done
    finish $((a_before - $(kept_kb)))
    ;;
  reveal)
    open "$(value item.path)" </dev/null
    ;;
  log)
    touch "$OPENSPOT_DATA/removed.log"
    open -t "$OPENSPOT_DATA/removed.log" </dev/null
    ;;
  rescan)
    scan
    ;;
  cache.scan)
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
