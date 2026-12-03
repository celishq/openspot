#!/bin/sh

# Prints one thing that goes: its symbol, then its words.
gone() {
  printf '\nbox=%s\nparent=gone\nclass=flex-row items-center gap-3\n' "$1"
  printf '\nicon=%s-icon\nparent=%s\nclass=size-6 shrink-0 text-accent\nvalue=%s\n' "$1" "$1" "$2"
  printf '\ntext=%s-words\nparent=%s\nclass=grow\ntitle=%s\n' "$1" "$1" "$3"
}

# Prints the page: what goes, then Keep me and Forget everything. With an argument, the second button asks for its second press.
page() {
  here=$(cd "${0%/*}" && pwd)
  printf 'frame=\nclass=gap-0\n'
  printf '\nbox=head\nclass=gap-1.5 px-1.5 pt-2\n'
  printf '\ntext=title\nparent=head\nclass=font-heading\ntitle=Breaking up with Openspot?\n'
  printf '\npicture=note\nparent=head\nclass=h-8 text-accent\ngrow=false\nicon=%s/broken-heart.svg\n' "$here"
  printf '\ntext=detail\nparent=head\nclass=font-lead text-secondary\ntitle=%s\n' "It's not you, it's us. The app stays, and it forgets all of this."
  printf '\nbox=gone\nclass=gap-3 px-1.5 pt-4\n'
  gone spots puzzlepiece.extension 'Your spots and what they keep'
  gone settings gearshape 'Your settings and your history'
  gone caches archivebox 'Its caches'
  gone keys key 'Your account and your secrets'
  printf '\ntext=trash\nclass=px-1.5 pt-4 text-secondary\ntitle=%s\n' "Files go to the Trash. Your account leaves for good, from your other Macs too, since iCloud Keychain tells them. Back up its words first."
  printf '\nbox=end\nclass=gap-part pt-4\n'
  printf '\nbutton=keep\nparent=end\ntitle=Keep me\nshortcut=escape\nclass=bg-accent\nclose=false\n'
  if [ -n "${1-}" ]; then
    printf '\nbutton=sure\nparent=end\ntitle=Press again to forget everything\nclass=bg-bad\nclose=false\n'
  else
    printf '\nbutton=forget\nparent=end\ntitle=Forget everything\nclose=false\n'
  fi
}

case "$1" in
  show) page ;;
  keep)
    openspot route close || exit 1
    openspot toast 'Glad you stayed'
    ;;
  forget) page sure ;;
  sure) exec openspot app forget ;;
  *)
    echo 'Forget everything cannot do that.' >&2
    exit 1
    ;;
esac
