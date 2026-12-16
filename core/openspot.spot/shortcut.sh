#!/bin/sh
. "$OPENSPOT_SH"
route=$(value openspot.route)
spot=${route%% *}
setting=${route#* }

# Prints the title of the action whose shortcut the page records.
action() {
  openspot setting list --spot "$spot" | awk -v row="$spot/$setting" '
    /^item=/ { found = substr($0, 6) == row }
    found && /^title=/ { print substr($0, 7); exit }
  '
}

# Prints the other actions that already use these keys, in any order of the modifiers, such as `Cup · Hold, Notes · Today`.
others() {
  openspot setting list | awk -v keys="$1" -v row="$spot/$setting" '
    function normal(text, part, count, i, j, swap, all) {
      count = split(tolower(text), part, "+")
      for (i = 1; i < count; i++) for (j = i + 1; j < count; j++) if (part[j] < part[i]) { swap = part[i]; part[i] = part[j]; part[j] = swap }
      for (i = 1; i <= count; i++) all = all "+" part[i]
      return all
    }
    function add() {
      if (is["kind"] == "key" && is["value"] != "" && is["item"] != row && normal(is["value"]) == normal(keys)) { printf "%s%s · %s", comma, is["name"], is["title"]; comma = ", " }
      split("", is)
    }
    /^$/ { add(); next }
    { at = index($0, "="); is[substr($0, 1, at - 1)] = substr($0, at + 1) }
    END { add() }
  '
}

# Prints the page: the keys, or the field that records them with an argument, then Save and Record another key.
page() {
  printf 'frame=%s\nclass=gap-0\n' "$route"
  printf '\nbox=head\nclass=gap-1.5 px-1.5 pt-2\n'
  printf '\ntext=title\nparent=head\nclass=font-heading\nvalue=Press its keys\n'
  printf '\ntext=detail\nparent=head\nclass=font-subheading text-secondary\n'
  openspot_kv value "They run $(action) from any app."
  printf '\nbox=body\nclass=pt-3\n'
  printf '\nfield=key\nparent=body\nclass=h-32\ntype=shortcut\n'
  openspot_kv value "$1"
  if [ -n "${2-}" ]; then printf 'recording=true\n'; else
    printf 'recording=false\n'
    also=$(others "$1")
    if [ -n "$also" ]; then
      printf '\ntext=clash\nparent=body\nclass=font-subheading text-warn px-1.5 pt-2\n'
      openspot_kv value "Also used by $also."
    fi
  fi
  printf '\nbox=end\nclass=gap-inner pt-4\n'
  printf '\nbutton=save\nparent=end\ntitle=Use these keys\nclass=bg-accent\nclose=false\n'
  printf '\nbutton=record\nparent=end\ntitle=Record other keys\nshortcut=backspace\nclose=false\n'
}

case "$1" in
  show)
    now=$(openspot setting get --spot "$spot" "$setting") || exit 1
    if [ -n "$now" ]; then page "$now"; else page '' recording; fi
    ;;
  key) page "$(value openspot.value)" ;;
  record) page "$(value key)" recording ;;
  save)
    keys=$(value key)
    if [ -n "$keys" ]; then openspot setting set --spot "$spot" "$setting" "$keys" || exit 1; fi
    openspot route close
    ;;
  *)
    echo 'Shortcut cannot do that.' >&2
    exit 1
    ;;
esac
