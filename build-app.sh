#!/bin/bash
# Builds "Net Worth.app" in this folder. Run it with: ./build-app.sh
set -euo pipefail
cd "$(dirname "$0")"

# 1. Compile the Swift code into a program.
swift build -c release

# 2. Wrap the program in a Mac app bundle (a folder macOS treats as an app).
#    It's assembled and signed in a temporary folder outside iCloud: iCloud
#    keeps re-adding Finder labels to files in synced folders like Desktop,
#    and codesign rejects them ("... or similar detritus not allowed").
APP="Net Worth.app"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
BUNDLE="$STAGE/$APP"
mkdir -p "$BUNDLE/Contents/MacOS" "$BUNDLE/Contents/Resources"
cp .build/release/NetWorth "$BUNDLE/Contents/MacOS/NetWorth"

# 3. Info.plist describes the app to macOS (name, id, minimum version).
cat > "$BUNDLE/Contents/Info.plist" <<'PLIST'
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

# 4. Sign it locally so macOS will open it on this Mac.
xattr -cr "$BUNDLE"
codesign --force --sign - "$BUNDLE"

# 5. Copy the signed app into this folder. Labels iCloud adds afterwards
#    don't stop it from opening.
rm -rf "$APP"
ditto "$BUNDLE" "$APP"
echo "Built: $(pwd)/$APP"
