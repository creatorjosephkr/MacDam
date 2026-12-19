#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${1:-1.0.0}"
BG_PATH="$ROOT_DIR/Resources/dmg-background.png"
DIST_DIR="$ROOT_DIR/dist"

cd "$ROOT_DIR"
mkdir -p "$DIST_DIR"

# 1. Generate styled DMG background
swift "$ROOT_DIR/scripts/generate-dmg-bg.swift" "$BG_PATH"

make_dmg() {
    local ARCH="$1"
    local LABEL="$2"
    local DMG_NAME="MacDam-${VERSION}-macOS-${LABEL}.dmg"
    local DMG_OUT="$DIST_DIR/$DMG_NAME"
    local VOL_NAME="맥담 (MacDam) ${VERSION}"
    local STAGE_DIR="/tmp/macdam-dmg-${LABEL}"
    local RW_DMG="/tmp/macdam-rw-${LABEL}.dmg"
    local MOUNT_DIR="/Volumes/$VOL_NAME"

    echo "==> Building ${LABEL} (${ARCH}) app bundle..."
    rm -rf "$STAGE_DIR" "$RW_DMG" "$DMG_OUT"
    mkdir -p "$STAGE_DIR/.background"

    "$ROOT_DIR/scripts/build-app.sh" --arch "$ARCH" --version "$VERSION" --out "$STAGE_DIR/MacDam.app"
    ln -s /Applications "$STAGE_DIR/Applications"
    cp "$BG_PATH" "$STAGE_DIR/.background/background.png"

    # Detach any leftover volume with the same name
    if [[ -d "$MOUNT_DIR" ]]; then
        hdiutil detach "$MOUNT_DIR" -force >/dev/null 2>&1 || true
    fi

    echo "==> Creating read-write DMG for ${LABEL}..."
    hdiutil create \
        -volname "$VOL_NAME" \
        -srcfolder "$STAGE_DIR" \
        -ov \
        -format UDRW \
        -fs HFS+ \
        "$RW_DMG" >/dev/null

    echo "==> Applying Finder layout for ${LABEL}..."
    hdiutil attach "$RW_DMG" -readwrite -noverify -noautoopen >/dev/null
    sleep 1

    osascript << APPLESCRIPT || true
tell application "Finder"
    tell disk "$VOL_NAME"
        open
        set current view of container window to icon view
        set toolbar visible of container window to false
        set statusbar visible of container window to false
        set the bounds of container window to {240, 180, 1000, 688}
        set theViewOptions to the icon view options of container window
        set arrangement of theViewOptions to not arranged
        set icon size of theViewOptions to 112
        set text size of theViewOptions to 14
        set background picture of theViewOptions to file ".background:background.png"
        set position of item "MacDam.app" of container window to {195, 228}
        set position of item "Applications" of container window to {565, 228}
        close
        open
        update without registering applications
        delay 1
    end tell
end tell
APPLESCRIPT

    sync
    hdiutil detach "$MOUNT_DIR" >/dev/null 2>&1 || hdiutil detach "$MOUNT_DIR" -force >/dev/null

    echo "==> Compressing final DMG: $DMG_OUT"
    hdiutil convert "$RW_DMG" -format UDZO -imagekey zlib-level=9 -o "$DMG_OUT" >/dev/null
    rm -rf "$STAGE_DIR" "$RW_DMG"

    ls -lh "$DMG_OUT"
}

make_dmg "arm64" "ARM"
make_dmg "x86_64" "intel"
echo "==> Done! Both DMGs created in $DIST_DIR"
