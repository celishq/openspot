#!/bin/sh
. "$(dirname "$0")/checks.sh"
need app/Shell app/QuickLook
found=$(grep -rnE --include='*.swift' '(NSWindow|NSPanel|NSWindowController)\(|class [A-Za-z]+: (NSWindow|NSPanel|NSWindowController)\b' app/Shell app/QuickLook | grep -vE '^app/Shell/(Window/AppWindow|Places/Float/FloatPanel|Places/Float/FloatMenuWindow|Access/AccessDragPanel|Places/Desktop/SpotDesktopPanel|App/SpotsPanel|App/SpotScreenBackdrop|App/SpotScreenGuides|Places/Toast/ToastPanel|ActionMenu/SpotSubmenuWindow|Mac/SpotScreenPick|Picture/SpotPicture)\.swift:')
if [ -n "$found" ]; then
  echo "Shell makes a window of its own. Open each app window as an AppWindow, so it has the chrome, the glass and the keys of the others:" >&2
  echo "$found" >&2
  exit 1
fi
echo "Windows check passed."
