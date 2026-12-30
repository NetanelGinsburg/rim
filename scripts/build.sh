#!/bin/zsh
# Builds the app into build/ as a normal Mac app. Usage: scripts/build.sh [--release]
# --release builds for Apple and Intel Macs and makes build/Rim.dmg, the file people download.
set -e
cd "${0:A:h}/.."
arch=()
[[ "$1" == "--release" ]] && arch=(--arch arm64 --arch x86_64)
swift build -c release --product Rim $arch
app="build/Rim.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp assets/Rim.icns "$app/Contents/Resources/Rim.icns"
cp LICENSE "$app/Contents/Resources/LICENSE.txt"
cp assets/netanel.jpg "$app/Contents/Resources/netanel.jpg"
cp "$(swift build -c release $arch --show-bin-path)/Rim" "$app/Contents/MacOS/Rim"
cat > "$app/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Rim</string>
<key>CFBundleIconFile</key><string>Rim</string>
<key>CFBundleIdentifier</key><string>com.netanel.rim</string>
<key>CFBundleName</key><string>Rim</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
<key>NSHighResolutionCapable</key><true/>
<key>NSHumanReadableCopyright</key><string>© 2026 Netanel Ginsburg</string>
</dict></plist>
P
# macOS ties the permission to the signature, so a real identity keeps it between builds. "-" works without one.
identity="-"
if security find-identity -v -p codesigning | grep -q "Apple Development"; then identity="Apple Development"; fi
codesign --force --sign "$identity" "$app"
echo "Built: $PWD/$app"
if [[ "$1" == "--release" ]]; then
  # dmgbuild lays out the window without opening it (https://github.com/dmgbuild/dmgbuild)
  tools=.build/dmgbuild
  [[ -x $tools/bin/dmgbuild ]] || { python3 -m venv $tools; $tools/bin/pip -q install dmgbuild==1.6.5; }
  rm -f build/Rim.dmg
  $tools/bin/dmgbuild -s scripts/dmg/settings.py Rim build/Rim.dmg
  echo "Packed: $PWD/build/Rim.dmg"
fi
