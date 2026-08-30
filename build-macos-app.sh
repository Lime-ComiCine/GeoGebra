#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OFFICIAL_APP="${GEOGEBRA_OFFICIAL_APP:-/Applications/GeoGebra Calculator Suite.app}"
WAR_DIR="$ROOT_DIR/source/web/web/war"
ICON_DIR="$ROOT_DIR/GeoGebra.icon/dist"
BUILD_DIR="$ROOT_DIR/build"
APP="$BUILD_DIR/GeoGebra.app"
INSTALL_APP="/Applications/GeoGebra Calculator Suite.app"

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

echo "Applying the local close/quit patch to main.js..."
# If the app template used is already this local build (because it was installed
# to /Applications), main.js is already patched and patch would fail. Only apply
# it when the official dialog handler is still present.
if grep -q "dialog.showMessageBox(win, dialogOptions)" \
	"$APP/Contents/Resources/app/main.js"; then
	(
		cd "$APP/Contents/Resources/app"
		patch -p1 -N < "$ROOT_DIR/patches/electron-main-close.patch"
	)
fi
if grep -q 'dialog.showMessageBox(win, dialogOptions)' \
	"$APP/Contents/Resources/app/main.js"; then
	echo "error: close dialog was not removed from main.js" >&2
	exit 1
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
# The official Electron template carries FinderInfo metadata that makes
# ad-hoc signatures fail strict verification. Remove it before signing.
xattr -r -d com.apple.FinderInfo "$APP" 2>/dev/null || true
xattr -cr "$APP"
find "$APP" -name '.DS_Store' -delete
codesign --force --deep --sign - "$APP"
# macOS/APFS can restore FinderInfo metadata after deep signing; remove it
# again so the resulting bundle passes `codesign --verify --deep --strict`.
xattr -r -d com.apple.FinderInfo "$APP" 2>/dev/null || true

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
# The copied bundle can carry FinderInfo metadata from the source build; remove
# it so the installed copy stays clean without touching the signature.
xattr -r -d com.apple.FinderInfo "$INSTALL_APP" 2>/dev/null || true
echo "Installed: $INSTALL_APP"

# Refresh LaunchServices and Dock so the replaced bundle's icon/name is not
# served from the stale cache created for the previous copy at the same path.
touch "$INSTALL_APP"
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
if [[ -x "$LSREGISTER" ]]; then
	"$LSREGISTER" -f "$INSTALL_APP"
fi
killall Dock 2>/dev/null || true

echo
echo "Done: $APP"
echo
echo "To launch:"
echo "  open \"$APP\""
