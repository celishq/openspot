#!/bin/sh
export LC_ALL=en_US.UTF-8
data="$OPENSPOT_DATA/snippets.json"
. "$OPENSPOT_SH"

# Makes a jq value safe for one line of a text block.
esc='def esc: gsub("\\\\"; "\\\\") | gsub("\n"; "\\n");'

load() {
  if [ -s "$data" ]; then cat "$data"; else echo '[]'; fi
}

# Changes the list with a jq filter and its options, which take a long text from stdin, and keeps the list as it was when
# jq fails. Each change waits for the one before it, so two quick changes never write over each other.
change() (
  lockf 9
  [ -s "$data" ] || echo '[]' > "$data"
  if jq -c "$@" "$data" > "$data.$$"; then
    mv "$data.$$" "$data"
  else
    rm -f "$data.$$"
    echo "Openspot couldn't change your snippets, so the list is as it was." >&2
    exit 1
  fi
) 9> "$OPENSPOT_DATA/snippets.lock"

content() {
  load | jq -e -j --arg id "$1" '.[] | select(.id == $id) | .content' || {
    echo "This snippet is gone." >&2
    exit 1
  }
}

# Prints the form of this action, with this title and the values on stdin.
form() {
  jq -r --arg action "$1" --arg title "$2" "$esc"'. as $v | "form=\($action)\ntitle=\($title)

field=content
title=Text
variant=multiline
value=\($v.content | esc)
required=true

field=title
title=Name
value=\($v.title | esc)"'
}

# Prints the first line of the text with words, cut to 40 characters.
first_line() {
  printf '%s' "$1" | sed -n '/[^[:space:]]/{s/^[[:space:]]*//;p;q;}' | cut -c 1-40
}

# Keeps the text as a new snippet under the title, leaves the page of its form, and selects it.
keep_snippet() {
  keep_id=$(uuidgen)
  printf '%s' "$2" | change --arg id "$keep_id" --arg title "$1" --rawfile content /dev/stdin '. + [{id: $id, title: $title, content: $content}]' || exit 1
  [ -z "$route" ] || openspot route back
  openspot select "$keep_id"
}

item=$(value openspot.item)
route=$(value openspot.route)

case "$1" in
  show)
    case "$route" in
      new:*)
        printf '%s' "${route#new:}" | form new "New snippet"
        exit 0
        ;;
      edit:*)
        load | jq -c --arg id "${route#edit:}" '.[] | select(.id == $id)' | form edit "Edit snippet"
        exit 0
        ;;
    esac
    printf 'box=list\nrole=list\nhotkeys=true\nnew=new\nreorder=move\n\n'
    printf 'button=press\ntitle=Copy\n\n'
    printf 'button=paste\ntitle=Paste\nshortcut=cmd+return\n\n'
    printf 'button=edit\ntitle=Edit\nshortcut=cmd+e\nclose=false\n\n'
    printf 'button=delete\ntitle=Delete\nshortcut=cmd+backspace\nconfirm=Deleting the snippet.\nclose=false\n\n'
    printf 'button=new\ntitle=New snippet\nshortcut=cmd+n\nscope=spot\nclose=false\nplaceholder=Text to keep\n\n'
    [ -s "$data" ] || exit 0
    jq -r "$esc"'.[] | "item=\(.id | esc)\ntitle=\(.title | esc)\ndetail=\(.content[0:2000] | gsub("\\s+"; " ") | .[0:200] | esc)\ntext=\(.content | esc)\n"' "$data"
    ;;
  new)
    title=$(value input.title)
    text=$(value input.content; printf x)
    # Asks on a page of its own, filled with what the call gave, until its form sends a text.
    if ! openspot_has title || [ -z "${text%x}" ]; then
      openspot route push "new:$(jq -nc --arg title "$title" --arg content "${text%x}" '{$title, $content}')" --title "New snippet"
      exit 0
    fi
    [ -n "$title" ] || title=$(first_line "${text%x}")
    keep_snippet "$title" "${text%x}"
    ;;
  save)
    # Keeps the text that was handed to it, named by its first line.
    text=$(value input.text; printf x)
    title=$(first_line "${text%x}")
    [ -n "$title" ] || exit 0
    keep_snippet "$title" "${text%x}"
    ;;
  edit)
    title=$(value input.title)
    text=$(value input.content; printf x)
    if [ -z "$title${text%x}" ]; then
      openspot route push "edit:$item" --title "Edit snippet"
      exit 0
    fi
    [ -z "$route" ] || item=${route#edit:}
    [ -n "$title" ] || title=$(first_line "${text%x}")
    printf '%s' "${text%x}" | change --arg id "$item" --arg title "$title" --rawfile content /dev/stdin 'map(if .id == $id then .title = $title | .content = $content else . end)' || exit 1
    [ -z "$route" ] || openspot route back
    openspot select "$item"
    ;;
  move)
    # Puts a snippet beside another one.
    before=$(value openspot.before)
    after=$(value openspot.after)
    change --arg id "$item" --arg beside "${before:-$after}" --argjson step "$([ -n "$before" ] && echo 0 || echo 1)" '
      map(select(.id == $id)) as $moved | map(select(.id != $id)) as $rest | ($rest | map(.id) | index($beside)) as $at
      | if $at == null then . else $rest[:$at + $step] + $moved + $rest[$at + $step:] end'
    ;;
  delete)
    change --arg id "$item" 'map(select(.id != $id))'
    ;;
  paste)
    text=$(content "$item" && printf x) || exit 1
    openspot clipboard paste --text "${text%x}" || exit 1
    ;;
  press)
    text=$(content "$item" && printf x) || exit 1
    printf '%s' "${text%x}" | openspot clipboard copy
    openspot notify Copied
    ;;
esac
