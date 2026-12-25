#!/bin/zsh
# Builds the app into build/ as a normal Mac app. Usage: scripts/build.sh
set -e
cd "${0:A:h}/.."
swift build -c release --product Rim
app="build/Rim.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp assets/Rim.icns "$app/Contents/Resources/Rim.icns"
cp "$(swift build -c release --show-bin-path)/Rim" "$app/Contents/MacOS/Rim"
cat > "$app/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Rim</string>
<key>CFBundleIconFile</key><string>Rim</string>
<key>CFBundleIdentifier</key><string>com.netanel.rim</string>
<key>CFBundleName</key><string>Rim</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.3</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
P
# macOS ties the permission to the signature, so a real identity keeps it between builds. "-" works without one.
identity="-"
if security find-identity -v -p codesigning | grep -q "Apple Development"; then identity="Apple Development"; fi
codesign --force --sign "$identity" "$app"
echo "Built: $PWD/$app"
