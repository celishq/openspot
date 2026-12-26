#!/bin/sh
. "$OPENSPOT_SH"
case "$1" in
  openspot.attachment.pick)
    app=$(value openspot.value)
    picked=$(openspot selection read "$app" 2>/dev/null)
    read=$?
    case "$picked" in
      text=*)
        printf '%s\ntitle=Selected text\n' "$picked" | openspot attachment add
        exit
        ;;
      *file=*)
        if [ "$(printf '%s\n' "$picked" | grep -c '^file=')" -gt 6 ]; then
          printf '%s\n' "$picked" | openspot attachment add
          exit
        fi
        selection_app=$(printf '%s\n' "$picked" | sed -n 's/^app=//p')
        printf '%s\n' "$picked" | sed -n 's/^file=//p' | while IFS= read -r selection_file; do
          openspot attachment add "file=$selection_file" "app=$selection_app"
        done
        exit
        ;;
    esac
    tab=$(openspot browser tab "$app" --description 2>/dev/null)
    case $?:$tab in
      0:?*) printf '%s\n' "$tab" | openspot attachment add ;;
      0:*) ;;
      *link=*) openspot browser tab "$app" ;;
      *) [ "$read" -eq 0 ] || openspot selection read "$app" ;;
    esac
    ;;
esac
