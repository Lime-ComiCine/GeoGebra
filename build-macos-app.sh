#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OFFICIAL_APP="${GEOGEBRA_OFFICIAL_APP:-/Applications/GeoGebra Calculator Suite.app}"
WAR_DIR="$ROOT_DIR/source/web/web/war"
ICON_DIR="$ROOT_DIR/GeoGebra.icon/dist"
BUILD_DIR="$ROOT_DIR/build"
INSTALL_APP="/Applications/GeoGebra Calculator Suite.app"

# The project lives under ~/Documents, which macOS treats as a synced folder.
# It continuously re-applies com.apple.FinderInfo to every .app bundle, which
# makes `codesign --deep` fail with "resource fork / Finder information".
# Stage the build in a temp dir outside that volume so signing stays clean.
STAGE_DIR="$(mktemp -d -t ggb-stage)"
trap 'rm -rf "$STAGE_DIR"' EXIT
APP="$STAGE_DIR/GeoGebra.app"

if [[ ! -d "$OFFICIAL_APP" ]]; then
	echo "error: Official app template not found: $OFFICIAL_APP" >&2
	exit 1
fi

if [[ ! -d "$WAR_DIR/web3d" ]]; then
	echo "error: GWT output is missing. Run:" >&2
	echo "  ./gradlew -p source/web :web:gwtCompile" >&2
	exit 1
fi

if [[ ! -f "$ICON_DIR/GeoGebra.icns" || ! -f "$ICON_DIR/Assets.car" ]]; then
	echo "Compiling GeoGebra.icon first..."
	"$ROOT_DIR/build-icon.sh"
fi

echo "Copying official Electron app template..."
rm -rf "$APP"
mkdir -p "$BUILD_DIR"
ditto "$OFFICIAL_APP" "$APP"

echo "Replacing web resources with the local build..."
rm -rf "$APP/Contents/Resources/app/html"
mkdir -p "$APP/Contents/Resources/app/html"
ditto "$WAR_DIR" "$APP/Contents/Resources/app/html"

# The Electron main process still looks for per-app .ico files on some
# platforms. Use the favicon from the local build when those are missing.
for icon_name in ggb graphing classic cas geometry notes; do
	cp "$APP/Contents/Resources/app/html/favicon.ico" \
		"$APP/Contents/Resources/app/html/${icon_name}.ico"
done

echo "Restoring the Electron platform bridge..."
cp "$OFFICIAL_APP/Contents/Resources/app/html/platform.js" \
	"$APP/Contents/Resources/app/html/platform.js"
# The local web build markers the online HTML with <!--LANGUAGE LINKS--> instead
# of loading platform.js. Electron needs that script to install the bundle LAF
# and the native unsaved-changes bridge; without it the web beforeunload handler
# blocks closing the window.
find "$APP/Contents/Resources/app/html" -maxdepth 1 -name '*.html' -type f \
	-exec perl -0pi -e 's/<!--LANGUAGE LINKS-->/<script src="platform.js"><\/script>/g' {} +
if ! grep -q '<script src="platform.js"></script>' \
	"$APP/Contents/Resources/app/html/suite.html"; then
	echo "error: platform.js was not injected into suite.html" >&2
	exit 1
fi

echo "Keeping the system close/quit behavior in main.js..."
# On macOS `win.removeMenu()` strips the native menu bar that owns the
# Command+Q / Command+W key equivalents, which kills those shortcuts (while
# the red close button, a title-bar control, keeps working). Rebuild the
# installed main.js every time so the menu always uses the native roles.
if [[ -f "$ROOT_DIR/patches/normalize_menu.pl" ]]; then
	perl "$ROOT_DIR/patches/normalize_menu.pl" \
		"$APP/Contents/Resources/app/main.js"
fi

echo "Installing compiled GeoGebra icons..."
cp "$ICON_DIR/GeoGebra.icns" "$APP/Contents/Resources/GeoGebra.icns"
cp "$ICON_DIR/GeoGebra.icns" "$APP/Contents/Resources/electron.icns"
cp "$ICON_DIR/Assets.car" "$APP/Contents/Resources/Assets.car"
rm -f "$APP/Contents/Resources/graphing.icns"

PLIST="$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleDisplayName GeoGebra" "$PLIST"
# CFBundleName must stay in sync with the helper app names used by Electron:
# Contents/Frameworks/<CFBundleName> Helper.app must exist.
/usr/libexec/PlistBuddy -c "Set :CFBundleName GeoGebra Calculator Suite" "$PLIST"
/usr/libexec/PlistBuddy -c "Set :CFBundleExecutable GeoGebra Calculator Suite" "$PLIST"
/usr/libexec/PlistBuddy -c "Set :CFBundleIconFile GeoGebra" "$PLIST"

if /usr/libexec/PlistBuddy -c "Print :CFBundleIconName" "$PLIST" >/dev/null 2>&1; then
	/usr/libexec/PlistBuddy -c "Set :CFBundleIconName GeoGebra" "$PLIST"
else
	/usr/libexec/PlistBuddy -c "Add :CFBundleIconName string GeoGebra" "$PLIST"
fi

# Use a separate bundle id so this local development app doesn't overwrite
# the official application's settings and preferences.
/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier org.geogebra.calculator.suite.dev" "$PLIST"

echo "Ad-hoc signing the app..."
rm -rf "$APP/Contents/_CodeSignature"
# The official Electron template carries FinderInfo / resource-fork /
# provenance metadata on the nested helper bundles that makes ad-hoc
# signatures fail strict verification. APFS re-adds some of it, so strip it
# before signing, retry once on failure, and strip it again afterwards.
cleanup_xattrs() {
	xattr -cr "$APP" 2>/dev/null || true
	xattr -r -d com.apple.FinderInfo "$APP" 2>/dev/null || true
	xattr -r -d com.apple.ResourceFork "$APP" 2>/dev/null || true
}
find "$APP" -name '.DS_Store' -delete
cleanup_xattrs
if ! codesign --force --deep --sign - "$APP"; then
	cleanup_xattrs
	codesign --force --deep --sign - "$APP"
fi
cleanup_xattrs

echo "Installing to $INSTALL_APP..."
if [[ -e "$INSTALL_APP" ]]; then
	if pgrep -f "$INSTALL_APP/Contents/MacOS/GeoGebra Calculator Suite" \
		>/dev/null 2>&1; then
		echo "GeoGebra is running; quitting before replacement..."
		osascript -e 'tell application "GeoGebra Calculator Suite" to quit' \
			>/dev/null 2>&1 || true
		sleep 1
	fi
fi
echo "Replacing existing app at: $INSTALL_APP"
ditto "$APP" "$INSTALL_APP"
 # The top-level bundle and nested helpers can pick up FinderInfo once copied
 # into a synced folder; remove it so the installed copy stays clean without
 # touching the (already valid) signature.
xattr -r -d com.apple.FinderInfo "$INSTALL_APP" 2>/dev/null || true
echo "Installed: $INSTALL_APP"

# Keep a copy of the built .app in the project so you can inspect / re-launch
# it from the workspace.
echo "Copying signed app to $BUILD_DIR/GeoGebra.app ..."
rm -rf "$BUILD_DIR/GeoGebra.app"
mkdir -p "$BUILD_DIR"
ditto "$APP" "$BUILD_DIR/GeoGebra.app"
xattr -r -d com.apple.FinderInfo "$BUILD_DIR/GeoGebra.app" 2>/dev/null || true

# Refresh LaunchServices and Dock so the replaced bundle's icon/name is not
# served from the stale cache created for the previous copy at the same path.
touch "$INSTALL_APP"
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
if [[ -x "$LSREGISTER" ]]; then
	"$LSREGISTER" -f "$INSTALL_APP"
fi
killall Dock 2>/dev/null || true

echo
echo "Done. Installed: $INSTALL_APP"
echo "Workspace copy: $BUILD_DIR/GeoGebra.app"
echo
echo "To launch:"
echo "  open \"$INSTALL_APP\""
