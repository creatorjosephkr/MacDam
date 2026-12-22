#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="macUSB"
DISPLAY_NAME="MacDam"
KOREAN_NAME="맥담"
VERSION="1.1.0"
ARCH=""
APP_BUNDLE="$ROOT_DIR/dist/${APP_NAME}.app"
ENTITLEMENTS="$ROOT_DIR/Resources/MacDam.entitlements"
SIGN_IDENTITY="${SIGN_IDENTITY:-}"
ADHOC=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --arch)
            ARCH="$2"
            shift 2
            ;;
        --out)
            APP_BUNDLE="$2"
            shift 2
            ;;
        --version)
            VERSION="$2"
            shift 2
            ;;
        --sign-identity)
            SIGN_IDENTITY="$2"
            shift 2
            ;;
        --adhoc)
            ADHOC=1
            shift
            ;;
        *)
            echo "Unknown option: $1" >&2
            exit 1
            ;;
    esac
done

cd "$ROOT_DIR"

if [[ -n "$ARCH" ]]; then
    swift build -c release --arch "$ARCH"
    BIN_PATH="$(swift build -c release --arch "$ARCH" --show-bin-path)/$APP_NAME"
else
    swift build -c release
    BIN_PATH="$(swift build -c release --show-bin-path)/$APP_NAME"
fi

if [[ ! -f "$BIN_PATH" ]]; then
    echo "Binary not found at $BIN_PATH" >&2
    exit 1
fi

rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources/ko.lproj" "$APP_BUNDLE/Contents/Resources/en.lproj"

cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
chmod +x "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

if [ -f "$ROOT_DIR/Resources/AppIcon.icns" ]; then
    cp "$ROOT_DIR/Resources/AppIcon.icns" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
fi

if [ -d "$ROOT_DIR/Resources/os_icons" ]; then
    mkdir -p "$APP_BUNDLE/Contents/Resources/os_icons"
    cp "$ROOT_DIR/Resources/os_icons/"*.png "$APP_BUNDLE/Contents/Resources/os_icons/"
fi

if [ -d "$ROOT_DIR/spon" ]; then
    mkdir -p "$APP_BUNDLE/Contents/Resources/spon"
    cp "$ROOT_DIR/spon/spon.svg" "$APP_BUNDLE/Contents/Resources/spon/"
    cp "$ROOT_DIR/spon/kakaobank.png" "$APP_BUNDLE/Contents/Resources/spon/"
    cp "$ROOT_DIR/spon/paypal.png" "$APP_BUNDLE/Contents/Resources/spon/"
fi

# Localized display names so Finder/Dock display "맥담" on Korean macOS and "MacDam" in English
cat > "$APP_BUNDLE/Contents/Resources/ko.lproj/InfoPlist.strings" << EOF
CFBundleName = "${KOREAN_NAME}";
CFBundleDisplayName = "${KOREAN_NAME}";
EOF

cat > "$APP_BUNDLE/Contents/Resources/en.lproj/InfoPlist.strings" << EOF
CFBundleName = "${DISPLAY_NAME}";
CFBundleDisplayName = "${DISPLAY_NAME}";
EOF

cat > "$APP_BUNDLE/Contents/Info.plist" << PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.creatorjosephkr.MacDam</string>
    <key>CFBundleName</key>
    <string>${DISPLAY_NAME}</string>
    <key>CFBundleDisplayName</key>
    <string>${DISPLAY_NAME}</string>
    <key>LSHasLocalizedDisplayName</key>
    <true/>
    <key>CFBundleDevelopmentRegion</key>
    <string>ko</string>
    <key>CFBundleLocalizations</key>
    <array>
        <string>ko</string>
        <string>en</string>
    </array>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSAppleEventsUsageDescription</key>
    <string>부팅 가능한 macOS 설치 디스크를 생성하기 위해 관리자 권한으로 createinstallmedia를 실행합니다.</string>
    <key>NSRemovableVolumesUsageDescription</key>
    <string>선택한 USB 또는 외장 디스크에 부팅 가능한 macOS 설치 미디어를 기록합니다.</string>
</dict>
</plist>
PLIST

xattr -cr "$APP_BUNDLE" 2>/dev/null || true

if [[ "$ADHOC" -eq 0 && -z "$SIGN_IDENTITY" ]]; then
    SIGN_IDENTITY="$(security find-identity -v -p codesigning 2>/dev/null | sed -n 's/.*"\(Developer ID Application:[^"]*\)".*/\1/p' | head -n 1 || true)"
fi

if [[ "$ADHOC" -eq 0 && -n "$SIGN_IDENTITY" ]]; then
    if [[ ! -f "$ENTITLEMENTS" ]]; then
        echo "Entitlements file not found at $ENTITLEMENTS" >&2
        exit 1
    fi
    codesign --force \
        --options runtime \
        --timestamp \
        --entitlements "$ENTITLEMENTS" \
        --sign "$SIGN_IDENTITY" \
        "$APP_BUNDLE"
    codesign --verify --deep --strict --verbose=2 "$APP_BUNDLE"
    echo "Signed with Developer ID: $SIGN_IDENTITY"
else
    codesign --force --sign - "$APP_BUNDLE"
    echo "Signed ad-hoc (no Developer ID identity used)"
fi

echo "Built: $APP_BUNDLE (arch: ${ARCH:-host}, version: $VERSION)"
