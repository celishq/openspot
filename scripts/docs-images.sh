#!/bin/sh
set -e
cd "$(dirname "$0")/.."
app=${OPENSPOT_APP:-.temp/dd/Build/Products/Debug/Openspot Nightly.app/Contents/MacOS/OpenspotNightly}
work=$PWD/.temp/docs-images
echo "This draws each picture from its frame in docs/images and runs no example. It shows each picture in the middle of the main screen and takes the keyboard focus for about a second per picture. A key typed then is lost."
rm -rf "$work"
mkdir -p "$work/spots" "$work/config" "$work/core" "$work/examples" docs/images
pages=$(grep -o '](docs/[^)#]*\.md)' SPOTS.md | sed -e 's/^](//' -e 's/)$//' | awk '!seen[$0]++')
awk -v out="$work/examples" '
  function emit(name, draw, card) {
    printf "%s", last > (out "/" name ".example"); close(out "/" name ".example")
    printf "%s", lasttoml > (out "/" name ".toml"); close(out "/" name ".toml")
    printf "%s", lastkind > (out "/" name ".kind"); close(out "/" name ".kind")
    printf "%s", draw > (out "/" name ".draw"); close(out "/" name ".draw")
    printf "%s", card > (out "/" name ".card"); close(out "/" name ".card")
    for (i = 1; i <= extras; i++) { printf "%s", more[i] > (out "/" name ".more." i); close(out "/" name ".more." i) }
    last = ""; lasttoml = ""; extras = 0
  }
  FNR == 1 { last = ""; lasttoml = ""; toml = ""; draw = ""; card = ""; extras = 0; first = 1; next_ = 1 }
  /^```(toml|sh|js|swift)$/ { inside = 1; text = ""; kind = substr($0, 4); next }
  inside && /^```$/ {
    inside = 0
    if (kind == "toml") { toml = text; next }
    if (kind != "js" && text !~ /^#!/) { more[++extras] = text; toml = ""; next }
    last = text; lastkind = kind; lasttoml = toml; toml = ""; draw = ""; card = ""; extras = 0
    if (first < next_) { emit(pending[first], pendingdraw[first], pendingcard[first]); first++ }
    next
  }
  inside { text = text $0 "\n"; next }
  /^<!-- card: [a-z]+ -->$/ { card = $3; next }
  /^!\[[^]]*\]\([.\/]*images\/[^)]*\.png\)$/ {
    name = $0; sub(/.*images\//, "", name); sub(/\.png\)$/, "", name)
    if (last == "") { pending[next_] = name; pendingdraw[next_] = draw; pendingcard[next_] = card; next_++ }
    else emit(name, draw, card)
    draw = ""; card = ""
  }
' $pages
stub() {
  case "$1" in
    battery) title=Battery value="84%%" ;;
    cpu) title=CPU value="12%%" ;;
    memory) title=Memory value="61%%" ;;
    *) title=$1 value="42" ;;
  esac
  mkdir -p "$work/spots/$1.spot"
  printf 'main = "%s.sh"\ntitle = "%s"\n\n[on]\nevery = 60\n' "$1" "$title" > "$work/spots/$1.spot/spot.toml"
  printf '#!/bin/sh\nprintf '"'"'item=v\\ntitle=%s\\n'"'"'\n' "$value" > "$work/spots/$1.spot/$1.sh"
  chmod +x "$work/spots/$1.spot/$1.sh"
}
: > "$work/drawn.txt"
for example in "$work"/examples/*.example; do
  name=$(basename "$example" .example)
  kind=$(cat "$work/examples/$name.kind")
  card=$(cat "$work/examples/$name.card")
  frame="docs/images/$name.frame"
  [ -f "$frame" ] || { echo "$frame is missing: write the frame that the example above the picture prints"; exit 1; }
  rm -rf "$work"/spots/*
  spot="$work/spots/$name.spot"
  mkdir -p "$spot/samples"
  manifest="$work/examples/$name.toml"
  cp "$manifest" "$spot/spot.toml"
  main=$(sed -n -E 's/^main = "(.*)"$/\1/p' "$manifest")
  cp "$example" "$spot/$main"
  [ "$kind" = js ] || chmod +x "$spot/$main"
  cp "$frame" "$spot/samples/$name.frame"
  number=0
  for file in $(sed -n -E 's/^(view|views|source) = //p' "$manifest" | tr -d '[]",'); do
    number=$((number + 1))
    cp "$work/examples/$name.more.$number" "$spot/$file"
  done
  for word in $(sed -n -E -e 's/^"grid\.[a-z]+" = //p' -e 's/^to = //p' "$manifest" | tr -d '[]",'); do
    [ -d "$work/spots/$word.spot" ] || stub "$word"
  done
  size=""
  [ -n "$card" ] && size="--card $card"
  "$app" --picture-on-screen --wallpapers "$PWD/docs/images/wallpapers" --spots "$work/spots" --config "$work/config" --core "$work/core" \
    render spot "$name" --sample "$name" $size "docs/images/$name.png"
  printf '%s %s\n' "$name" "$(cat "$manifest" "$frame" | shasum -a 256 | cut -d' ' -f1)" >> "$work/drawn.txt"
  rm -f "docs/images/$name.example" "docs/images/$name.toml"
  echo "docs/images/$name.png"
done
sort "$work/drawn.txt" > docs/images/drawn.txt
rm -rf "$work/config"/* "$work/spots"/*
cp -R docs/sample/. "$work/spots/"
rm "$work/spots/config.toml"
cp -R store/system.spot "$work/spots/"
cp docs/sample/config.toml "$work/config/config.toml"
"$app" --spots "$work/spots" --config "$work/config" --core "$work/core" check spots >/dev/null
"$app" --picture-on-screen --wallpapers "$PWD/docs/images/wallpapers" --spots "$work/spots" --config "$work/config" --core "$work/core" \
  render panel docs/images/panel.png
echo docs/images/panel.png
