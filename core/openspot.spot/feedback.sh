#!/bin/sh
. "$OPENSPOT_SH"
nl='
'

# Send Feedback: a message, with an email or handle only while no account is signed in, and the details of this Mac
# unless the switch is off. Send Feedback in a card's ⌘K menu names that spot. A signed-in send is signed as the account.
# The message is kept as a draft until it is sent.

api=https://api.openspot.sh/feedback
about="$OPENSPOT_DATA/about"
pending="$OPENSPOT_DATA/pending"
draft="$OPENSPOT_DATA/draft"
unreached="Openspot couldn't reach its server. Check your connection, then send it again."

# Succeeds when an account is signed in.
signed_in() {
  case "$(openspot account show 2>/dev/null)" in *signedIn=true*) return 0 ;; esac
  return 1
}

# Prints the details that a send includes: the app, macOS and the Mac.
details() {
  version=$(openspot app status 2>/dev/null | sed -n 's/^version=//p')
  printf 'Openspot %s\nmacOS %s\n%s\n' "${version:-unknown}" "$(sw_vers -productVersion 2>/dev/null)" "$(sysctl -n hw.model 2>/dev/null)"
}

# Prints the page with the message $1, the contact $2 and the switch $3, and the reason $4 of a send that failed.
page() {
  spot=$(cat "$about" 2>/dev/null)
  printf 'frame=\nclass=gap-section\n'
  if [ -n "$spot" ]; then openspot_kv title "Feedback about $spot"; fi
  printf '\nfield=message\nclass=grow\nvariant=multiline\nrequired=true\nplaceholder=What should we fix or add?\n'
  openspot_kv value "$1"
  if ! signed_in; then
    printf '\nfield=contact\ntitle=Email or handle\nplaceholder=Optional, if you want a reply\n'
    openspot_kv value "$2"
  fi
  printf '\nfield=details\ntitle=Include details\ntype=bool\n'
  openspot_kv value "${3:-true}"
  printf '\ntext=sent\nclass=text-secondary\n'
  openspot_kv value "Sends $(details | awk 'NR > 1 { printf ", " } { printf "%s", $0 }')${spot:+, and the spot $spot}"
  if [ -n "$4" ]; then
    printf '\ntext=reason\nclass=text-warn\n'
    openspot_kv value "$4"
  fi
  openspot_foot send Send cancel Cancel Sending
}

# Prints the JSON body of a send.
body() {
  spot=$(cat "$about" 2>/dev/null)
  extra=
  [ "$(value input.details)" = false ] || extra=$(details)
  [ -z "$spot" ] || extra=$(printf 'Spot: %s\n%s' "$spot" "$extra")
  contact=
  signed_in || contact=$(value input.contact)
  jq -n --arg message "$(value input.message)" --arg details "$extra" --arg contact "$contact" \
    '{ message: $message } + (if $details == "" then {} else { details: $details } end) + (if $contact == "" then {} else { contact: $contact } end)'
}

case "$1" in
  show)
    if [ -f "$pending" ]; then mv "$pending" "$about"; else rm -f "$about"; fi
    page "$(cat "$draft" 2>/dev/null)"
    ;;
  message | contact | details)
    typed=$(value input.message; printf x)
    openspot_keep "$draft" "${typed%x}"
    page "${typed%x}" "$(value input.contact)" "$(value input.details)"
    ;;
  about)
    value input.openspot.item > "$pending"
    exec openspot spot open openspot/feedback
    ;;
  cancel) exec openspot route close ;;
  send)
    json=$(body)
    set -- -sS --max-time 20 -H 'Content-Type: application/json' --data-binary @- -w '\n%{http_code}'
    if signed_in && auth=$(printf '%s' "$json" | openspot account authorize --method POST --body - "$api"); then
      set -- "$@" -H "Authorization: $auth"
    fi
    answer=$(printf '%s' "$json" | curl "$@" "$api" 2>/dev/null)
    status=${answer##*"$nl"}
    case "$status" in
      2??)
        rm -f "$about" "$draft"
        openspot route close
        openspot notify 'Sent. Thank you for your feedback.'
        ;;
      *)
        reason=$(printf '%s' "${answer%"$nl"*}" | jq -r '.error // empty' 2>/dev/null)
        page "$(value input.message)" "$(value input.contact)" "$(value input.details)" \
          "${reason:-$unreached}"
        ;;
    esac
    ;;
  *)
    echo 'Send Feedback cannot do that.' >&2
    exit 1
    ;;
esac
