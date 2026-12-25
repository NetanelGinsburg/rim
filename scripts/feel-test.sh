#!/bin/zsh
# Builds the feel test into build/ as a normal Mac app. Usage: scripts/feel-test.sh
set -e
cd "${0:A:h}/.."
swift build -c release --product FeelTest
app="build/Rim Feel Test.app"
mkdir -p "$app/Contents/MacOS"
cp "$(swift build -c release --show-bin-path)/FeelTest" "$app/Contents/MacOS/FeelTest"
cat > "$app/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>FeelTest</string>
<key>CFBundleIdentifier</key><string>com.netanel.rim.feeltest</string>
<key>CFBundleName</key><string>Rim Feel Test</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.1</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
P
identity="-"
if security find-identity -v -p codesigning | grep -q "Apple Development"; then identity="Apple Development"; fi
codesign --force --sign "$identity" "$app"
echo "Built: $PWD/$app"
