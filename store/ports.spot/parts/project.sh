# Prints the project of the folder $1: the closest folder with a .git, or else the folder itself when it is a plain one of
# the home folder. Prints nothing for a folder of no project.
project() {
  case $1 in "$HOME"/*) ;; *) return 0 ;; esac
  root=$1
  while [ "$root" != "$HOME" ]; do
    [ ! -e "$root/.git" ] || { printf %s "$root"; return; }
    root=${root%/*}
  done
  case $1 in "$HOME/Library"/* | "$HOME"/.* | "$HOME"/*/.*) ;; *) printf %s "$1" ;; esac
}

# Prints the branch that the project $1 has out, when the folder people picked in Settings lets this read it.
branch() {
  git=$1/.git
  if [ -f "$git" ]; then
    { read -r line < "$git"; } 2>/dev/null || return 0
    git=${line#gitdir: }
    case $git in /*) ;; *) git=$1/$git ;; esac
  fi
  { read -r head < "$git/HEAD"; } 2>/dev/null || return 0
  case $head in "ref: refs/heads/"*) printf %s "${head#ref: refs/heads/}" ;; esac
}
