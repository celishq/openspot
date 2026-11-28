#!/bin/sh
# Puts the front tab of the browser in front in the panel's field, with its title, where Tab offers it to each spot that
# takes a link. It reads the tab only when Tab picks its chip over a browser, whose bundle ID comes as input.value.
# open opens a page in a browser, or in the default browser; close closes the front tab of a browser only while it
# shows the page given, so that another spot, such as Snooze, never closes a tab it did not mean.
. "$OPENSPOT_SH"

# The word AppleScript uses for the front tab of a browser: Safari's, or that of a browser built on Chromium.
front_tab() {
  case "$1" in
    com.apple.Safari|com.apple.SafariTechnologyPreview) printf 'current tab' ;;
    com.google.Chrome|com.google.Chrome.canary|company.thebrowser.Browser|company.thebrowser.dia|com.brave.Browser|com.microsoft.edgemac|com.vivaldi.Vivaldi|com.operasoftware.Opera) printf 'active tab' ;;
  esac
}

case "$1" in
  attachment.pick) tab=$(openspot browser tab "$(value input.value)") && printf '%s\n' "$tab" | openspot attachment add ;;
  open)
    if [ -n "$(value input.app)" ]; then open -b "$(value input.app)" "$(value input.url)"; else open "$(value input.url)"; fi
    ;;
  close)
    app=$(value input.app)
    words=$(front_tab "$app")
    [ -n "$words" ] || exit 0
    shown=$(openspot browser tab "$app" | sed -n 's/^url=//p')
    [ "$shown" = "$(value input.url)" ] || exit 0
    osascript -e "tell application id \"$app\" to close $words of front window" >/dev/null 2>&1
    ;;
esac
