#!/bin/sh
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
out=$1
work=$(mktemp -d "${TMPDIR:-/tmp}/words-samples.XXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir -p "$out"
sed 's/export default/var handlers =/' "$root/store/words.spot/words.js" > "$work/words.js"
draw() {
  printf 'print(openspot.answer(%s).slice(0, -1))\n' "$1" > "$work/call.js"
  TZ=UTC /System/Library/Frameworks/JavaScriptCore.framework/Versions/A/Helpers/jsc "$root/scripts/samples/words.js" "$root/app/Core/Runtime/Run/InlineScript.js" "$work/words.js" "$work/call.js"
}
draw "frame(new Book(words), new Session(due.map((key) => ({ key }))), now)" > "$out/1-a-word-to-review.frame"
draw "frame(new Book(words), new Session(due.map((key) => ({ key, isShown: key === 'w1.front' }))), now)" > "$out/2-its-answer.frame"
draw "frame(new Book([]), new Session(), now)" > "$out/3-no-words-yet.frame"
