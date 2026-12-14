#!/bin/sh
. "$OPENSPOT_SH"

# Prints the value of a key in the first block of the grant.
field() {
  printf '%s\n' "$grant" | awk -v key="$1=" 'NF == 0 { exit } index($0, key) == 1 { print substr($0, length(key) + 1); exit }'
}

# Prints the ask as the alert shows it: the grant's title and line, then the button the grant names, and Not Now.
page() {
  grant=$(openspot access grant) || exit 1
  printf 'frame=\nclass=gap-4\n'
  printf '\nbox=head\nclass=gap-1.5 px-1.5 pt-2\n'
  if [ -z "$grant" ]; then
    printf '\ntext=title\nparent=head\nclass=font-heading\nvalue=You’re all set\n'
    return
  fi
  printf '\ntext=title\nparent=head\nclass=font-heading\nvalue=%s\n' "$(field ask)"
  printf '\ntext=message\nparent=head\nclass=text-secondary\nvalue=%s\n' "$(field message)"
  printf '\nbox=end\nclass=gap-inner pt-1\n'
  printf '\nbutton=open\nparent=end\ntitle=%s\nclass=bg-accent\nclose=false\n' "$(field allow)"
  printf '\nbutton=later\nparent=end\ntitle=Not Now\nshortcut=escape\nclose=false\n'
}

case "$1" in
  show) page ;;
  open) exec openspot access grant --next ;;
  later) exec openspot route close ;;
  *)
    echo 'Allow cannot do that.' >&2
    exit 1
    ;;
esac
