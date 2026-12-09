# The shell helper of Openspot. `. "$OPENSPOT_SH"` gives `esc`, `value`, `openspot_value`, `openspot_input`, `openspot_kv`,
# `openspot_item`, `openspot_items`, `openspot_words`, `openspot_group`, `openspot_serve`, `openspot_keep` and `openspot_paste`.
# Loading starts `cat` once, and each function starts `sed`, `tr` or `awk` only above 1 KB, where a shell loop is too slow.

# Whether Openspot keeps the script running, which it says with OPENSPOT_STAYS.
_openspot_stays=${OPENSPOT_STAYS-}

# All of stdin, read once now, because each `$(value id)` runs in a subshell that would lose it. A staying script keeps
# its stdin for its calls, so this leaves it alone there, and `openspot_serve` fills it with the stdin of each call.
_openspot_stdin=
if [ -z "$_openspot_stays" ]; then
  _openspot_stdin=$(/bin/cat; printf x)
  _openspot_stdin=${_openspot_stdin%x}
fi

_openspot_nl='
'
_openspot_cr=$(printf '\r')

# Writes text as a value: a backslash as `\\`, a new line as `\n` and a carriage return as `\r`. It works on the text in
# memory, so the text touches no file.
esc() {
  if [ "${#1}" -gt 1024 ]; then
    printf '%s\n' "$1" | LC_ALL=C /usr/bin/sed -e 's/\\/\\\\/g' -e "s/$_openspot_cr/\\\\r/g" -e '$!s/$/\\n/' | LC_ALL=C /usr/bin/tr -d '\n'
    return
  fi
  _openspot_left=${1-}
  _openspot_done=
  while :; do
    case $_openspot_left in
      *\\*) _openspot_done=$_openspot_done${_openspot_left%%\\*}\\\\ _openspot_left=${_openspot_left#*\\} ;;
      *) _openspot_left=$_openspot_done$_openspot_left; break ;;
    esac
  done
  _openspot_done=
  while :; do
    case $_openspot_left in
      *"$_openspot_cr"*) _openspot_done=$_openspot_done${_openspot_left%%"$_openspot_cr"*}\\r _openspot_left=${_openspot_left#*"$_openspot_cr"} ;;
      *) _openspot_left=$_openspot_done$_openspot_left; break ;;
    esac
  done
  _openspot_done=
  while :; do
    case $_openspot_left in
      *"$_openspot_nl"*) _openspot_done=$_openspot_done${_openspot_left%%"$_openspot_nl"*}\\n _openspot_left=${_openspot_left#*"$_openspot_nl"} ;;
      *) printf %s "$_openspot_done$_openspot_left"; return ;;
    esac
  done
}

# Prints the real text of each value of a key from stdin, such as `value setting.city`, `value input.title` or `value openspot.event`,
# one per line: `\n` as a new line, `\r` as a carriage return and `\\` as a backslash. A name that stdin lacks reads the
# input of that name, so `value url` reads `input.url`. It prints nothing when stdin has neither.
value() {
  case $_openspot_nl$_openspot_stdin in
    *"$_openspot_nl${1-}="*) _openspot_value "${1-}" ;;
    *) _openspot_value "input.${1-}" ;;
  esac
}

# Succeeds when stdin holds a line of the key, or of the input of that name, even with no value, such as each field
# that a form sends.
openspot_has() {
  case $_openspot_nl$_openspot_stdin in
    *"$_openspot_nl${1-}="* | *"${_openspot_nl}input.${1-}="*) return 0 ;;
  esac
  return 1
}

_openspot_value() (
  if [ "${#_openspot_stdin}" -gt 1024 ]; then
    printf %s "$_openspot_stdin" |
      _OPENSPOT_ID=${1-} LC_ALL=C /usr/bin/awk 'index($0, ENVIRON["_OPENSPOT_ID"] "=") == 1 { if (seen++) printf "%s", "\\n"; printf "%s", substr($0, length(ENVIRON["_OPENSPOT_ID"]) + 2) }' |
      LC_ALL=C /usr/bin/sed -e 's/\\\\/\
/g' -e "s/\\\\r/$_openspot_cr/g" -e 's/\\\([^n]\)/\
\1/g' -e 's/\\$/\
/' -e 's/\\n/\\/g' |
      LC_ALL=C /usr/bin/tr '\n\\' '\\\n'
    return
  fi
  _openspot_key=${1-}
  _openspot_seen=
  _openspot_left=$_openspot_stdin
  while [ -n "$_openspot_left" ]; do
    case $_openspot_left in
      *"$_openspot_nl"*) _openspot_line=${_openspot_left%%"$_openspot_nl"*} _openspot_left=${_openspot_left#*"$_openspot_nl"} ;;
      *) _openspot_line=$_openspot_left _openspot_left= ;;
    esac
    case $_openspot_line in
      "$_openspot_key="*)
        [ -z "$_openspot_seen" ] || printf '\n'
        _openspot_seen=1
        _openspot_line=${_openspot_line#"$_openspot_key="}
        set -f
        IFS=\\
        set -- $_openspot_line
        _openspot_plain=1
        for _openspot_part; do
          if [ -n "$_openspot_plain" ]; then
            printf %s "$_openspot_part"
            _openspot_plain=
          else
            case $_openspot_part in
              '') printf '\\'; _openspot_plain=1 ;;
              n*) printf '\n%s' "${_openspot_part#n}" ;;
              r*) printf '\r%s' "${_openspot_part#r}" ;;
              *) printf '\\%s' "$_openspot_part" ;;
            esac
          fi
        done
        ;;
    esac
  done
)

# Prints the real text of each value of a key from a text, such as the frame that an `openspot` call prints, as `value`
# does from stdin.
openspot_value() (
  _openspot_stdin=${2-}
  value "${1-}"
)

# Prints the stdin of the call as it came.
openspot_input() {
  printf %s "$_openspot_stdin"
}

# Sets `_openspot_text` to the real text of a value: `\n` as a new line, `\r` as a carriage return and `\\` as a
# backslash. It starts `sed` and `tr` only above 1 KB.
_openspot_decode() {
  if [ "${#1}" -gt 1024 ]; then
    _openspot_text=$(printf %s "$1" | LC_ALL=C /usr/bin/sed -e 's/\\\\/\
/g' -e "s/\\\\r/$_openspot_cr/g" -e 's/\\\([^n]\)/\
\1/g' -e 's/\\$/\
/' -e 's/\\n/\\/g' | LC_ALL=C /usr/bin/tr '\n\\' '\\\n'; printf x)
    _openspot_text=${_openspot_text%x}
    return
  fi
  _openspot_text=
  _openspot_rest=$1
  while :; do
    case $_openspot_rest in
      *\\*)
        _openspot_text=$_openspot_text${_openspot_rest%%\\*}
        _openspot_rest=${_openspot_rest#*\\}
        case $_openspot_rest in
          n*) _openspot_text=$_openspot_text$_openspot_nl _openspot_rest=${_openspot_rest#n} ;;
          r*) _openspot_text=$_openspot_text$_openspot_cr _openspot_rest=${_openspot_rest#r} ;;
          \\*) _openspot_text=$_openspot_text\\ _openspot_rest=${_openspot_rest#\\} ;;
          *) _openspot_text=$_openspot_text\\ ;;
        esac
        ;;
      *)
        _openspot_text=$_openspot_text$_openspot_rest
        return
        ;;
    esac
  done
}

# Reads the next call block of a staying script from stdin, and fails at the end of stdin (protocol: Without the helper). It sets `_openspot_call`, `_openspot_token`,
# `_openspot_args` with one written argument on each line, and `_openspot_stdin` with the other lines of the block, the stdin
# of the call. A stop block gives no call.
_openspot_next() {
  _openspot_call= _openspot_token= _openspot_args= _openspot_stdin= _openspot_count=0
  while IFS= read -r _openspot_line; do
    case $_openspot_line in
      '') [ -z "$_openspot_call" ] || return 0 ;;
      call=*) _openspot_call=${_openspot_line#call=} ;;
      token=*) _openspot_token=${_openspot_line#token=} ;;
      arg=*)
        [ "$_openspot_count" = 0 ] || _openspot_args=$_openspot_args$_openspot_nl
        _openspot_args=$_openspot_args${_openspot_line#arg=}
        _openspot_count=$((_openspot_count + 1))
        ;;
      *) [ -z "$_openspot_call" ] || _openspot_stdin=$_openspot_stdin$_openspot_line$_openspot_nl ;;
    esac
  done
  return 1
}

# Runs a function with the three parts of each call: its arguments, its variables and its stdin (protocol: Without the helper). A script that runs
# once runs it once, with the arguments after its name, and returns its code. A staying script runs it for each call block
# on stdin, one at a time, and prints `call=<n>` before its output and `end=<n>` after it. The function gets an empty
# stdin: the stdin of the call stays in memory, for `value` and `openspot_input`, so it touches no file and no pipe.
openspot_serve() {
  _openspot_main=$1
  shift
  if [ -z "$_openspot_stays" ]; then
    "$_openspot_main" "$@" </dev/null
    return
  fi
  while _openspot_next; do
    set --
    _openspot_left=$_openspot_args
    while [ "$_openspot_count" -gt 0 ]; do
      _openspot_decode "${_openspot_left%%"$_openspot_nl"*}"
      set -- "$@" "$_openspot_text"
      case $_openspot_left in
        *"$_openspot_nl"*) _openspot_left=${_openspot_left#*"$_openspot_nl"} ;;
        *) break ;;
      esac
    done
    printf 'call=%s\n---\n' "$_openspot_call"
    OPENSPOT_LINK=$_openspot_token
    "$_openspot_main" "$@" </dev/null
    printf '\n---\nend=%s\n---\n' "$_openspot_call"
  done
}

# Prints one line of a block with its value written for you, so that a new line or a backslash in the value stays in it (protocol: Lines).
openspot_kv() {
  printf '%s=' "$1"
  esc "${2-}"
  printf '\n'
}

# Prints one item, an `item` block, after a blank line: its id and title, and its detail and icon when they are given, each
# written for you (protocol: Lines). Each argument after them is one more `key=value` line, and `press=<title>` adds a
# `button=press` of the item with that title. More lines of an item with no press can follow with `openspot_kv`.
openspot_item() {
  _openspot_row=$1
  printf '\n'
  openspot_kv item "$1"
  openspot_kv title "${2-}"
  [ -z "${3-}" ] || openspot_kv detail "$3"
  [ -z "${4-}" ] || openspot_kv icon "$4"
  if [ $# -gt 4 ]; then shift 4; else set --; fi
  _openspot_press=
  for _openspot_line; do
    case $_openspot_line in
      press=*) _openspot_press=${_openspot_line#press=} ;;
      *?=*) openspot_kv "${_openspot_line%%=*}" "${_openspot_line#*=}" ;;
    esac
  done
  [ -z "$_openspot_press" ] || { printf '\nbutton=press\n'; openspot_kv parent "$_openspot_row"; openspot_kv title "$_openspot_press"; }
}

# Prints words over a line of detail, after a blank line: a `text` of the id given, and a `text` of `<id>-detail` in the
# detail's font and colour, both in the parent when one is given. A fifth argument is the class of the words.
openspot_words() {
  printf '\n'
  openspot_kv text "$1"
  [ -z "${4-}" ] || openspot_kv parent "$4"
  [ -z "${5-}" ] || openspot_kv class "$5"
  openspot_kv value "${2-}"
  printf '\n'
  openspot_kv text "$1-detail"
  [ -z "${4-}" ] || openspot_kv parent "$4"
  printf 'class=font-detail text-secondary\n'
  openspot_kv value "${3-}"
}

# Prints a group of a list, after a blank line: its heading, a `text` of `<id>-head`, then its `box`, both in the parent
# when one is given.
openspot_group() {
  printf '\n'
  openspot_kv text "$1-head"
  [ -z "${3-}" ] || openspot_kv parent "$3"
  printf 'class=font-section\n'
  openspot_kv value "${2-}"
  printf '\n'
  openspot_kv box "$1"
  [ -z "${3-}" ] || openspot_kv parent "$3"
}

# Prints a line for each block of stdin, such as what an `openspot` command printed: the first value of each key given,
# split by tabs, and an empty field for a key the block lacks.
openspot_rows() {
  LC_ALL=C /usr/bin/awk -v keys="$*" '
    BEGIN { count = split(keys, wanted, " ") }
    function flush(  line, i) {
      if (!held) return
      line = ""
      for (i = 1; i <= count; i++) line = line (i > 1 ? "\t" : "") found[wanted[i]]
      print line
      split("", found)
      held = 0
    }
    /^$/ { flush(); next }
    { at = index($0, "="); if (at) { key = substr($0, 1, at - 1); if (!(key in found)) found[key] = substr($0, at + 1); held = 1 } }
    END { flush() }
  '
}

# Prints an item for each line of stdin, an `item` block or one of the kind given, such as `number`. A line holds its id, title, detail
# and icon split by tabs, and after them any more `key=value` fields of the block. A `press=<title>` field adds a
# `button=press` of the row with that title, after all the rows. Each backslash is written for you, and an empty field
# prints no line (protocol: Lines).
openspot_items() {
  LC_ALL=C /usr/bin/sed -e 's/\\/\\\\/g' -e "s/$_openspot_cr/\\\\r/g" | LC_ALL=C /usr/bin/awk -F '\t' -v kind="${1:-item}" '
    NF {
      printf "\n%s=%s\n", kind, $1
      if ($2 != "") printf "title=%s\n", $2
      if ($3 != "") printf "detail=%s\n", $3
      if ($4 != "") printf "icon=%s\n", $4
      for (i = 5; i <= NF; i++) {
        if (substr($i, 1, 6) == "press=") { row[++presses] = $1; press[presses] = substr($i, 7) }
        else if ($i != "") print $i
      }
    }
    END {
      if (NR) print ""
      for (i = 1; i <= presses; i++) printf "%sbutton=press\nparent=%s\ntitle=%s\n", (i > 1 ? "\n" : ""), row[i], press[i]
    }'
}

# Keeps a text in a file as a whole: the second argument, or all of stdin with no second argument. It writes a new file
# beside the old one and moves it into place, so that a reader gets the whole old text or the whole new one. It makes the
# folder of the file, and fails with the old file as it was.
openspot_keep() {
  case $1 in */*) /bin/mkdir -p "${1%/*}" 2>/dev/null || return 1 ;; esac
  _openspot_part=$(/usr/bin/mktemp "$1.XXXXXX" 2>/dev/null) || return 1
  if [ $# -gt 1 ]; then printf %s "$2"; else /bin/cat; fi > "$_openspot_part" && /bin/mv -f "$_openspot_part" "$1" && return 0
  /bin/rm -f "$_openspot_part"
  return 1
}

# Adds a line to a file when the file lacks it, and takes it out when the file holds it, keeping the file whole.
openspot_toggle() {
  if /usr/bin/grep -Fxq -- "$2" "$1" 2>/dev/null; then
    /usr/bin/grep -Fxv -- "$2" "$1" | openspot_keep "$1"
  else
    { /bin/cat "$1" 2>/dev/null; printf '%s\n' "$2"; } | openspot_keep "$1"
  fi
}

# Prints the buttons at the foot of a sheet: an act in the accent colour on cmd+return, when its title is given, then a
# button that leaves. A fifth argument is what the act says while it waits.
openspot_foot() {
  printf '\nbox=foot\nclass=card:hidden gap-inner pt-4\n'
  if [ -n "${2-}" ]; then
    printf '\n'
    openspot_kv button "$1"
    printf 'parent=foot\nclass=bg-accent\n'
    openspot_kv title "$2"
    printf 'shortcut=cmd+return\n'
    [ -z "${5-}" ] || openspot_kv wait "$5"
    printf 'close=false\n'
  fi
  printf '\n'
  openspot_kv button "$3"
  printf 'parent=foot\n'
  openspot_kv title "$4"
  printf 'close=false\n'
}

# Pastes a text into the front app, then puts back the text that the clipboard held, also when the paste fails. A clipboard
# that held no text is cleared, so the pasted text does not stay on it. It returns the code of the paste, and prints what
# the paste prints. It needs `uses=clipboard`.
openspot_paste() {
  _openspot_held=$(openspot clipboard read </dev/null 2>/dev/null; printf x)
  printf %s "${1-}" | openspot clipboard copy > /dev/null || return
  openspot clipboard paste </dev/null
  _openspot_code=$?
  [ "$_openspot_code" != 0 ] || sleep "${_openspot_paste_pause:-0.3}"
  printf %s "${_openspot_held%x}" | openspot clipboard copy > /dev/null
  return "$_openspot_code"
}
