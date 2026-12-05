#!/bin/sh
export LC_ALL=en_US.UTF-8
. "$OPENSPOT_SH"
kept="$OPENSPOT_DATA/tones"
tone_names="none light medium-light medium medium-dark dark"

# Prints the items of the emoji and of the symbols. It keeps them, with the times of change of the app and of macOS and
# the languages of the Mac, and makes them again when one of these differs.
glyph_rows() {
  rows="$OPENSPOT_DATA/rows"
  set -f
  set -- $(defaults read -g AppleLanguages 2>/dev/null)
  set +f
  stamp="$(stat -n -L -f '%Fc ' "$(command -v openspot)" /System/Library/CoreServices/SystemVersion.plist 2>/dev/null)$*"
  kept_stamp=''
  [ -f "$rows.stamp" ] && IFS= read -r kept_stamp <"$rows.stamp"
  if [ -s "$rows" ] && [ "$stamp" = "$kept_stamp" ]; then
    cat "$rows"
    return
  fi
  rm -f "$OPENSPOT_DATA"/rows.[0-9]* "$OPENSPOT_DATA"/rows-* "$OPENSPOT_DATA/tone"
  whole=true
  openspot emoji list >"$rows.$$" || whole=false
  openspot symbols list >>"$rows.$$" || whole=false
  cat "$rows.$$"
  if [ "$whole" = true ]; then
    mv "$rows.$$" "$rows"
    printf '%s\n' "$stamp" >"$rows.stamp"
  else
    rm -f "$rows.$$"
  fi
}

# Keeps the tone of one emoji, named by its yellow form, and forgets it when the tone is none. It writes to a temp name,
# then moves it, so that the file is never half written.
remember() {
  touch "$kept"
  awk -F '\t' -v yellow="$1" -v tone="$2" '$1 != yellow { print } END { if (tone != "none") print yellow "\t" tone }' "$kept" >"$kept.$$" &&
    mv "$kept.$$" "$kept"
}

case "$1" in
  show)
    printf 'frame=\nclass=gap-inner\n\nfield=search\nvariant=search\n\n'
    printf 'box=a\nrole=list\nclass=grid grid-cols-7\n\n'
    printf 'button=press\nparent=a\ntitle=Copy\n\n'
    printf 'button=paste\nparent=a\ntitle=Paste\nshortcut=cmd+return\n\n'
    for tone_name in $tone_names; do
      case $tone_name in
        none) tone_title=Yellow ;;
        *) tone_title="$(printf '%s' "$tone_name" | awk '{ print toupper(substr($0, 1, 1)) substr($0, 2) }') skin tone" ;;
      esac
      printf 'button=tone-%s\nparent=a\ntitle=%s\n\n' "$tone_name" "$tone_title"
    done
    # Each glyph sits in the items and shows only its icon. An emoji with tones=, which it keeps as data.tones=, shows in the tone kept for it, hides
    # only the button of that tone, and gives each other tone button its glyph; any other glyph hides every tone button.
    touch "$kept"
    glyph_rows | awk -v names="$tone_names" '
      BEGIN { count = split(names, name, " ") }
      FILENAME == ARGV[1] { split($0, pair, "\t"); tone[pair[1]] = pair[2]; next }
      function flush(   i, forms, form, chosen, place) {
        if (!lines) return
        forms = ""
        for (i = 1; i <= lines; i++) if (index(line[i], "tones=") == 1) forms = substr(line[i], 7)
        if (forms != "") {
          split(forms, form, " ")
          chosen = (form[1] in tone) ? tone[form[1]] : "none"
          place = 1
          for (i = 1; i <= count; i++) if (name[i] == chosen) place = i
        }
        for (i = 1; i <= lines; i++) {
          if (forms != "" && index(line[i], "item=") == 1) print "item=" form[place]
          else if (forms != "" && index(line[i], "icon=") == 1) print "icon=" form[place]
          else if (index(line[i], "tones=") == 1) print "data." line[i]
          else print line[i]
          if (i == 1) { print "parent=a"; print "class=sr-only" }
        }
        if (forms != "") {
          print "hides=tone-" chosen
          for (i = 1; i <= count; i++) if (name[i] != chosen) print "icon.tone-" name[i] "=" form[i]
        } else for (i = 1; i <= count; i++) print "hides=tone-" name[i]
        print ""
        lines = 0
      }
      NF { line[++lines] = $0; next }
      { flush() }
      END { flush() }
    ' "$kept" -
    ;;
  tone-*)
    picked=${1#tone-}
    set -f
    set -- $(value openspot.item.data.tones)
    set +f
    yellow=$1
    for tone_name in $tone_names; do
      [ "$tone_name" = "$picked" ] && break
      shift
    done
    remember "$yellow" "$picked"
    printf '%s' "$1" | openspot clipboard copy
    openspot notify Copied
    ;;
  press)
    printf '%s' "$(value openspot.item)" | openspot clipboard copy
    openspot notify Copied
    ;;
  paste)
    previous=$(openspot clipboard read; printf x)
    printf '%s' "$(value openspot.item)" | openspot clipboard copy
    openspot clipboard paste || exit 1
    sleep 0.3
    if [ "$previous" != x ]; then
      printf '%s' "${previous%x}" | openspot clipboard copy
    fi
    ;;
esac
