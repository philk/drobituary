#!/bin/zsh
# Builds "Drobituary.app" next to this script.
set -eu
cd "${0:A:h}"
command -v blood >/dev/null || PATH="$HOME/.blood/bin:$PATH"
blood build drobituary.main -o drobituary
app="Drobituary.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp mac/icon/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
mv drobituary "$app/Contents/MacOS/drobituary"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleName</key><string>Drobituary</string>
	<key>CFBundleIdentifier</key><string>io.github.philk.drobituary</string>
	<key>CFBundleExecutable</key><string>drobituary</string>
	<key>CFBundleIconFile</key><string>AppIcon</string>
	<key>CFBundlePackageType</key><string>APPL</string>
	<key>CFBundleShortVersionString</key><string>0</string>
	<key>CFBundleVersion</key><string>1</string>
	<key>LSMinimumSystemVersion</key><string>15.0</string>
	<key>NSHighResolutionCapable</key><true/>
	<key>LSUIElement</key><true/>
	<key>NSLocalNetworkUsageDescription</key><string>Drobituary talks to the Drobo on your network.</string>
</dict>
</plist>
PLIST
# The version is the one in mac/package.blood.
plutil -replace CFBundleShortVersionString -string "$(sed -n 's/^ *version: "\(.*\)"$/\1/p' mac/package.blood)" "$app/Contents/Info.plist"
codesign --force --sign - "$app"
# macOS keeps showing an old icon until the app itself has a newer date.
touch "$app"
echo "Built $PWD/$app"
