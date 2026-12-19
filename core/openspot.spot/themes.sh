#!/bin/sh
. "$OPENSPOT_SH"
nl='
'

# The themes, the built-in ones first, with the one in use checked. Return uses a theme. A built-in theme can't change,
# so its rows hide Rename, Move to Trash and Open file. Copy prompt pushes the page `prompt:<name>`, where the person
# describes a look and copies a prompt that hands the theme to their agent.

# Prints the list of themes.
list() {
  themes=$(openspot theme list) || exit 1
  printf 'box=list\nrole=list\nrecents=false\n\nbutton=press\ntitle=Use\nclose=false\n\n'
  printf 'button=duplicate\ntitle=Duplicate\nclose=false\n\nbutton=rename\ntitle=Rename\nclose=false\n\n'
  printf 'button=delete\ntitle=Move to Trash\nshortcut=cmd+backspace\nconfirm=Moving the theme to the Trash.\nclose=false\n\n'
  printf 'button=file\ntitle=Open file\n\nbutton=prompt\ntitle=Copy prompt\nclose=false\n'
  printf '%s\n' "$themes" | awk 'BEGIN { RS = ""; FS = "\n" }
    { delete f
      for (i = 1; i <= NF; i++) { n = index($i, "="); f[substr($i, 1, n - 1)] = substr($i, n + 1) }
      printf "\nitem=%s\ntitle=%s\nicon=paintpalette\n", f["item"], f["item"]
      if (f["builtin"] == "true") printf "detail=Built in\nhides=rename\nhides=delete\nhides=file\n"
      if (f["used"] == "true") printf "checked=true\n" }'
  used=$(printf '%s\n' "$themes" | awk 'BEGIN { RS = ""; FS = "\n" } /\nused=true/ { sub(/^item=/, "", $1); print $1; exit }')
  printf '\nitem=new-theme\ntitle=New theme…\ndetail=Describe it to your agent\nicon=plus\n'
  printf 'hides=duplicate\nhides=rename\nhides=delete\nhides=file\nhides=prompt\naction=route push prompt:%s\n' "$used"
}

# Prints the page of theme $2 with the words $1 in its field, and the words of its button in $3.
page() {
  printf 'frame=\nclass=gap-section\n\n'
  printf 'field=describe\nclass=grow\nvariant=multiline\nplaceholder=Describe the look you want for %s\n' "$2"
  openspot_kv value "$1"
  printf '\nbutton=copy\ntitle=%s\nclass=bg-accent\nshortcut=cmd+return\nclose=false\n' "${3:-Copy prompt}"
}

route=$(value openspot.route)
case "$route" in
  prompt:*)
    theme=${route#prompt:}
    draft="$OPENSPOT_DATA/prompts/$theme.draft"
    # The words of the field: the ones on stdin when the page sends them, or else the draft that a last call kept.
    case "$nl$(openspot_input)" in
      *"${nl}input.describe="*)
        typed=$(value input.describe; printf x)
        typed=${typed%x}
        openspot_keep "$draft" "$typed"
        ;;
      *)
        typed=$(cat "$draft" 2>/dev/null; printf x)
        typed=${typed%x}
        ;;
    esac
    case "$1" in
      show | describe) page "$typed" "$theme" ;;
      copy)
        words=$(openspot prompt theme "$theme" "$typed") || exit 1
        printf '%s' "$words" | openspot clipboard copy || exit 1
        rm -f "$draft"
        openspot notify 'Prompt copied. Paste it into your agent.'
        page "$typed" "$theme" "✓ Copied"
        printf -- '---\n'
        sleep 1.5
        page "$typed" "$theme"
        ;;
      *)
        echo 'Themes cannot do that.' >&2
        exit 1
        ;;
    esac
    ;;
  *)
    theme=$(value openspot.item)
    case "$1" in
      show) list ;;
      press) openspot theme use "$theme" >/dev/null && list ;;
      duplicate)
        said=$(openspot theme duplicate "$theme") || exit 1
        openspot notify "$said"
        list
        ;;
      rename)
        if [ -z "$(value input.name)" ]; then
          printf 'form=rename\nclass=gap-inner\ntitle=Rename %s\n\nfield=name\ntitle=Name\n' "$theme"
          openspot_kv value "$theme"
          exit 0
        fi
        name=$(value input.name)
        said=$(openspot theme rename "$theme" "$name") || exit 1
        name=${said#"Renamed the theme $theme to "}
        openspot select "${name%.}"
        list
        ;;
      delete)
        said=$(openspot theme delete "$theme") || exit 1
        openspot notify "$said"
        list
        ;;
      file) exec openspot theme open "$theme" ;;
      prompt) openspot route push "prompt:$theme" --title "$theme" ;;
      *)
        echo 'Themes cannot do that.' >&2
        exit 1
        ;;
    esac
    ;;
esac
