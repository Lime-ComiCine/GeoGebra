#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SOURCE_ICON="$SCRIPT_DIR/GeoGebra.icon"
DIST_DIR="$SOURCE_ICON/dist"

# Icon Composer's actual ictool ships inside the app bundle. The one in
# Developer/usr/bin is only a thin wrapper and does not expose --export-image.
XCODE_PATH="$(xcode-select -p)"
ICON_COMPOSER_ICTOOL="$XCODE_PATH/../Applications/Icon Composer.app/Contents/Executables/ictool"

if [[ -x "$ICON_COMPOSER_ICTOOL" ]]; then
	ICTOOL="$ICON_COMPOSER_ICTOOL"
elif command -v ictool >/dev/null 2>&1; then
	ICTOOL="$(command -v ictool)"
else
	echo "error: Icon Composer is not installed. Install Xcode 26 or later." >&2
	exit 1
fi

ACTOOL="$(xcrun --find actool 2>/dev/null || true)"
if [[ -z "$ACTOOL" ]]; then
	echo "error: actool was not found. Install Xcode and run xcode-select." >&2
	exit 1
fi

if ! command -v iconutil >/dev/null 2>&1 || ! command -v sips >/dev/null 2>&1; then
	echo "error: iconutil and sips are required on macOS." >&2
	exit 1
fi

DESIGN_GENERATION="${GGB_ICON_DESIGN_GENERATION:-27}"
WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/ggb-icon-build.XXXXXX")"
trap 'rm -rf "$WORK_DIR"' EXIT

mkdir -p "$DIST_DIR" "$WORK_DIR/actool"

echo "Compiling GeoGebra.icon with actool..."
"$ACTOOL" "$SOURCE_ICON" \
	--compile "$WORK_DIR/actool" \
	--platform macosx \
	--minimum-deployment-target 14.0 \
	--target-device mac \
	--app-icon GeoGebra \
	--include-all-app-icons \
	--standalone-icon-behavior all \
	--output-partial-info-plist "$WORK_DIR/partial-info.plist" \
	--output-format human-readable-text \
	--notices --warnings --errors

cp "$WORK_DIR/actool/GeoGebra.icns" "$DIST_DIR/GeoGebra.icns"
cp "$WORK_DIR/actool/Assets.car" "$DIST_DIR/Assets.car"
cp "$WORK_DIR/partial-info.plist" "$DIST_DIR/partial-info.plist"

echo "Exporting light and dark PNGs..."
"$ICTOOL" "$SOURCE_ICON" \
	--export-image \
	--output-file "$WORK_DIR/icon-light.png" \
	--platform macOS \
	--rendition Default \
	--width 1024 --height 1024 --scale 1 \
	--design-generation "$DESIGN_GENERATION"

"$ICTOOL" "$SOURCE_ICON" \
	--export-image \
	--output-file "$WORK_DIR/icon-dark.png" \
	--platform macOS \
	--rendition Dark \
	--width 1024 --height 1024 --scale 1 \
	--design-generation "$DESIGN_GENERATION"

cp "$WORK_DIR/icon-light.png" "$DIST_DIR/GeoGebra-1024.png"
cp "$WORK_DIR/icon-dark.png" "$DIST_DIR/GeoGebra-Dark-1024.png"
sips -z 512 512 "$WORK_DIR/icon-light.png" --out "$DIST_DIR/GeoGebra-512.png" >/dev/null
sips -z 512 512 "$WORK_DIR/icon-dark.png" --out "$DIST_DIR/GeoGebra-Dark-512.png" >/dev/null

echo "Building a static dark ICNS fallback..."
ICONSET="$WORK_DIR/GeoGebra-Dark.iconset"
mkdir -p "$ICONSET"

sips -z 16 16 "$WORK_DIR/icon-dark.png" --out "$ICONSET/icon_16x16.png" >/dev/null
sips -z 32 32 "$WORK_DIR/icon-dark.png" --out "$ICONSET/icon_16x16@2x.png" >/dev/null
sips -z 32 32 "$WORK_DIR/icon-dark.png" --out "$ICONSET/icon_32x32.png" >/dev/null
sips -z 64 64 "$WORK_DIR/icon-dark.png" --out "$ICONSET/icon_32x32@2x.png" >/dev/null
sips -z 128 128 "$WORK_DIR/icon-dark.png" --out "$ICONSET/icon_128x128.png" >/dev/null
sips -z 256 256 "$WORK_DIR/icon-dark.png" --out "$ICONSET/icon_128x128@2x.png" >/dev/null
sips -z 256 256 "$WORK_DIR/icon-dark.png" --out "$ICONSET/icon_256x256.png" >/dev/null
sips -z 512 512 "$WORK_DIR/icon-dark.png" --out "$ICONSET/icon_256x256@2x.png" >/dev/null
sips -z 512 512 "$WORK_DIR/icon-dark.png" --out "$ICONSET/icon_512x512.png" >/dev/null
cp "$WORK_DIR/icon-dark.png" "$ICONSET/icon_512x512@2x.png"

iconutil -c icns "$ICONSET" -o "$DIST_DIR/GeoGebra-Dark.icns"

echo
echo "Done. Outputs are in: $DIST_DIR"
find "$DIST_DIR" -maxdepth 1 -type f -print | sort
