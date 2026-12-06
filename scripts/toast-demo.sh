#!/bin/sh
set -e
cd "$(dirname "$0")/.."
mkdir -p .temp
[ -d .temp/openspot/spots ] || make dev-state >/dev/null
folder=.temp/openspot/spots/toast-demo.spot
rm -rf "$folder"
mkdir -p "$folder"
printf 'main = "toast-demo.sh"\ntitle = "Toast Demo"\nicon = "bell"\n\n[actions.upload]\ntitle = "Show an upload"\n\n[actions.done]\n' > "$folder/spot.toml"
cat > "$folder/toast-demo.sh" <<'SPOT'
#!/bin/sh
case "$1" in
  show) printf 'item=upload\ntitle=Show an upload\n' ;;
  upload)
    openspot notify --id upload --action done --detail "This takes a moment." Uploading 3 files.
    sleep 2
    openspot notify --id upload --action done --icon tray --detail "Click to finish." Uploaded 2 of 3 files.
    ;;
  done) openspot notify 'The click ran the action `done`.' ;;
esac
SPOT
chmod +x "$folder/toast-demo.sh"
(cd app && xcodegen generate >/dev/null)
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project app/Openspot.xcodeproj -scheme Openspot -configuration Debug \
  -destination 'platform=macOS' -derivedDataPath .temp/dd build -quiet >.temp/toast-demo.log 2>&1 || { grep error: .temp/toast-demo.log; exit 1; }
openspot=".temp/dd/Build/Products/Debug/Openspot Nightly.app/Contents/Helpers/openspot"
"$openspot" notify 'Saved `Invoice.pdf` to Downloads.'
sleep 0.6
"$openspot" notify 'Copied the link.'
sleep 0.6
"$openspot" spot run toast-demo upload >/dev/null
sleep 0.6
printf 'frame=\nclass=flex-row items-center gap-2\ntitle=Backup at 72%%\n\nnumber=done\nvalue=72\nmax=100\nunit=%%\nvariant=ring\n\nbox=words\n\ntext=title\nparent=words\nvalue=Backup\n\ntext=detail\nparent=words\nclass=font-detail text-secondary\nvalue=72%% of 40 GB\n' |
  "$openspot" notify --id backup
echo "Notifications went to the Debug app, the last drawn from blocks. Hover over them to hold them, and click Uploaded to run its action. Quit it with $openspot app quit."
