#!/bin/zsh
# Draws background.tiff (normal and Retina size in one file) from background.html. Needs Google Chrome.
set -e
cd "${0:A:h}"
t=$(mktemp -d)
for s in 1 2; do
  "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --user-data-dir="$t/chrome$s" --hide-scrollbars --window-size=640,625 \
    --force-device-scale-factor=$s --virtual-time-budget=5000 --screenshot="$t/$s.png" "file://$PWD/background.html" 2>/dev/null
done
sips -s dpiWidth 144 -s dpiHeight 144 "$t/2.png" >/dev/null
tiffutil -cathidpicheck "$t/1.png" "$t/2.png" -out background.tiff
