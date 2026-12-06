#!/bin/sh
# Puts what you selected in the app in front in the panel's field, where Tab offers it to each spot that takes it: each
# file selected in Finder as an attachment of its own, all of them as one attachment past 6, or the text selected in any other app.
# It reads when the panel opens, and adds nothing when nothing is selected.
case "$1" in
  show)
    app=$(openspot front app | sed -n 's/^app=//p')
    [ -n "$app" ] || exit 0
    picked=$(openspot selection read "$app") || exit 1
    [ -n "$picked" ] || exit 0
    case "$picked" in
      text=*) printf '%s\ntitle=Selected text\n' "$picked" | openspot attachment add ;;
      *)
        if [ "$(printf '%s\n' "$picked" | grep -c '^file=')" -gt 6 ]; then
          printf '%s\n' "$picked" | openspot attachment add
          exit
        fi
        selection_app=$(printf '%s\n' "$picked" | sed -n 's/^app=//p')
        printf '%s\n' "$picked" | sed -n 's/^file=//p' | while IFS= read -r selection_file; do
          openspot attachment add "file=$selection_file" "app=$selection_app"
        done
        ;;
    esac
    ;;
esac
