#!/bin/zsh
# Builds "Drobo Admin.app" next to this script.
set -eu
cd "${0:A:h}"
command -v blood >/dev/null || PATH="$HOME/.blood/bin:$PATH"
blood build drobo_admin.main -o drobo_admin
app="Drobo Admin.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp mac/icon/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
mv drobo_admin "$app/Contents/MacOS/drobo_admin"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleName</key><string>Drobo Admin</string>
	<key>CFBundleIdentifier</key><string>local.drobo-admin</string>
	<key>CFBundleExecutable</key><string>drobo_admin</string>
	<key>CFBundleIconFile</key><string>AppIcon</string>
	<key>CFBundlePackageType</key><string>APPL</string>
	<key>CFBundleShortVersionString</key><string>0.3.0</string>
	<key>CFBundleVersion</key><string>1</string>
	<key>LSMinimumSystemVersion</key><string>15.0</string>
	<key>NSHighResolutionCapable</key><true/>
	<key>LSUIElement</key><true/>
	<key>NSLocalNetworkUsageDescription</key><string>Drobo Admin talks to the Drobo on your network.</string>
</dict>
</plist>
PLIST
codesign --force --sign - "$app"
# macOS keeps showing an old icon until the app itself has a newer date.
touch "$app"
echo "Built $PWD/$app"
