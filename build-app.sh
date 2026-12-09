#!/bin/bash
# Builds "Net Worth.app" in this folder. Run it with: ./build-app.sh
set -euo pipefail
cd "$(dirname "$0")"

# 1. Compile the Swift code into a program.
swift build -c release

# 2. Wrap the program in a Mac app bundle (a folder macOS treats as an app).
APP="Net Worth.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/NetWorth "$APP/Contents/MacOS/NetWorth"

# 3. Info.plist describes the app to macOS (name, id, minimum version).
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>Net Worth</string>
    <key>CFBundleDisplayName</key><string>Net Worth</string>
    <key>CFBundleIdentifier</key><string>local.networth.tracker</string>
    <key>CFBundleExecutable</key><string>NetWorth</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>0.1</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>LSApplicationCategoryType</key><string>public.app-category.finance</string>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

# 4. Remove hidden file labels (extended attributes). Folders synced by
#    iCloud, like Desktop, add Finder/iCloud labels that codesign rejects
#    ("resource fork, Finder information, or similar detritus not allowed").
xattr -cr "$APP"

# 5. Sign it locally so macOS will open it on this Mac.
codesign --force --sign - "$APP"
echo "Built: $(pwd)/$APP"
