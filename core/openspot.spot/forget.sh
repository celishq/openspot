#!/bin/sh

# Prints one thing that goes: its symbol, then its words.
gone() {
  printf '\nbox=%s\nparent=gone\nclass=flex-row items-center gap-3\n' "$1"
  printf '\npicture=%s-icon\nparent=%s\nclass=size-6 shrink-0 text-accent\nvalue=%s\n' "$1" "$1" "$2"
  printf '\ntext=%s-words\nparent=%s\nclass=grow\ntitle=%s\n' "$1" "$1" "$3"
}

# Succeeds when an account is kept and its words are not backed up yet.
unsaved() {
  shown=$(openspot account show 2>/dev/null) || return 1
  case "$shown" in *signedIn=true*) ;; *) return 1 ;; esac
  case "$shown" in *backedUp=true*) return 1 ;; esac
}

# Prints the page: what goes, with a warning and Back up while the account's words are not backed up, then Keep me and Forget everything.
page() {
  here=$(cd "${0%/*}" && pwd)
  printf 'frame=\nclass=gap-0\n'
  printf '\nbox=head\nclass=gap-1.5 px-1.5 pt-2\n'
  printf '\ntext=title\nparent=head\nclass=font-heading\ntitle=Breaking up with Openspot?\n'
  printf '\npicture=note\nparent=head\nclass=h-8 text-accent\ngrow=false\nvalue=%s/broken-heart.svg\n' "$here"
  printf '\ntext=detail\nparent=head\nclass=font-subheading text-secondary\ntitle=%s\n' "It's not you, it's us. The app stays, and it forgets all of this."
  printf '\nbox=gone\nclass=gap-3 px-1.5 pt-4\n'
  gone spots puzzlepiece.extension 'Your spots and what they keep'
  gone settings gearshape 'Your settings and your history'
  gone caches archivebox 'Its caches'
  gone keys key 'Your account and your secrets'
  if unsaved; then
    printf '\ntext=trash\nclass=px-1.5 pt-4 text-warn\ntitle=%s\n' "Files go to the Trash. Your account's words aren't backed up, so it leaves for good, from your other Macs too."
    printf '\nbox=end\nclass=gap-inner pt-4\n'
    printf '\nbutton=backup\nparent=end\ntitle=Back up my words\n'
  else
    printf '\ntext=trash\nclass=px-1.5 pt-4 text-secondary\ntitle=%s\n' "Files go to the Trash. Your account leaves your other Macs too, since iCloud Keychain tells them."
    printf '\nbox=end\nclass=gap-inner pt-4\n'
  fi
  printf '\nbutton=keep\nparent=end\ntitle=Keep me\nshortcut=escape\nclass=bg-accent\nclose=false\n'
  printf '\nbutton=forget\nparent=end\ntitle=Forget everything\nconfirm=Press again to forget everything\nclose=false\n'
}

case "$1" in
  show) page ;;
  keep)
    openspot route close || exit 1
    openspot notify 'Glad you stayed'
    ;;
  backup) exec openspot app settings --at account ;;
  forget) exec openspot app forget ;;
  *)
    echo 'Forget everything cannot do that.' >&2
    exit 1
    ;;
esac
