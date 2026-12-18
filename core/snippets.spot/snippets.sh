#!/bin/sh
export LC_ALL=en_US.UTF-8
data="$OPENSPOT_DATA/snippets.json"
. "$OPENSPOT_SH"

# Makes a jq value safe for one line of a text block.
esc='def esc: gsub("\\\\"; "\\\\") | gsub("\n"; "\\n");'

load() {
  if [ -s "$data" ]; then cat "$data"; else echo '[]'; fi
}

store() {
  cat > "$data.$$" && mv "$data.$$" "$data"
}

content() {
  load | jq -e -j --arg id "$1" '.[] | select(.id == $id) | .content' || {
    echo "This snippet is gone." >&2
    exit 1
  }
}

# Prints the form of this action, with this title and these values.
form() {
  jq -nr --arg action "$1" --arg title "$2" --argjson v "$3" "$esc"'"form=\($action)\ntitle=\($title)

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
  load | jq -c --arg id "$keep_id" --arg title "$1" --arg content "$2" '. + [{id: $id, title: $title, content: $content}]' | store
  [ -z "$route" ] || openspot route back
  openspot select "$keep_id"
}

item=$(value openspot.item)
route=$(value openspot.route)

case "$1" in
  show)
    case "$route" in
      new:*)
        form new "New snippet" "${route#new:}"
        exit 0
        ;;
      edit:*)
        form edit "Edit snippet" "$(load | jq -c --arg id "${route#edit:}" '.[] | select(.id == $id)')"
        exit 0
        ;;
    esac
    printf 'box=list\nrole=list\nhotkeys=true\nnew=new\n\n'
    printf 'button=press\ntitle=Copy\n\n'
    printf 'button=paste\ntitle=Paste\nshortcut=cmd+return\n\n'
    printf 'button=edit\ntitle=Edit\nshortcut=cmd+e\nclose=false\n\n'
    printf 'button=delete\ntitle=Delete\nshortcut=cmd+backspace\nconfirm=Deleting the snippet.\nclose=false\n\n'
    printf 'button=new\ntitle=New snippet\nshortcut=cmd+n\nscope=spot\nclose=false\nplaceholder=Text to keep\n\n'
    [ -s "$data" ] || exit 0
    jq -r "$esc"'.[] | "item=\(.id | esc)\ntitle=\(.title | esc)\ndetail=\(.content | gsub("\\s+"; " ") | .[0:200] | esc)\n"' "$data"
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
    load | jq -c --arg id "$item" --arg title "$title" --arg content "${text%x}" 'map(if .id == $id then .title = $title | .content = $content else . end)' | store
    [ -z "$route" ] || openspot route back
    openspot select "$item"
    ;;
  delete)
    load | jq -c --arg id "$item" 'map(select(.id != $id))' | store
    ;;
  paste)
    text=$(content "$item" && printf x) || exit 1
    previous=$(openspot clipboard read; printf x)
    printf '%s' "${text%x}" | openspot clipboard copy
    openspot clipboard paste || exit 1
    sleep 0.3
    if [ "$previous" != x ]; then
      printf '%s' "${previous%x}" | openspot clipboard copy
    fi
    ;;
  press)
    text=$(content "$item" && printf x) || exit 1
    printf '%s' "${text%x}" | openspot clipboard copy
    openspot notify Copied
    ;;
esac
