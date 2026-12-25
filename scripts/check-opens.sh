#!/bin/sh
. "$(dirname "$0")/checks.sh"
need app/Shell
found=$(grep -rnE --include='*.swift' '(NSWorkspace\.shared|[wW]orkspace)\.open\(' app/Shell | grep -v 'configuration:')
[ -z "$found" ] || { printf 'This open holds the main thread until the other app has launched; await NSWorkspace.shared.opens(_:):\n%s\n' "$found" >&2; exit 1; }
echo "Opens check passed."
