#!/bin/zsh
set -euo pipefail

SCRIPT_DIR="${0:A:h}"
PROJECT_DIR="${SCRIPT_DIR:h}"
BUILD_ROOT="${KEYLOCALE_BUILD_ROOT:-$PROJECT_DIR/.build}"
OUTPUT_DIR="${KEYLOCALE_OUTPUT_DIR:-$PROJECT_DIR/dist}"
APP_NAME=KeyTandem
APP_DIR="$OUTPUT_DIR/$APP_NAME.app"

cd "$PROJECT_DIR"
swift build -c release --arch arm64 --arch x86_64 --scratch-path "$BUILD_ROOT"
BUILD_DIR="$(swift build -c release --arch arm64 --arch x86_64 --scratch-path "$BUILD_ROOT" --show-bin-path)"

mkdir -p "$OUTPUT_DIR"
STAGING_DIR="$(mktemp -d "$OUTPUT_DIR/.$APP_NAME-build.XXXXXX")"
STAGED_APP="$STAGING_DIR/$APP_NAME.app"
PREVIOUS_APP="$STAGING_DIR/previous-$APP_NAME.app"

mkdir -p "$STAGED_APP/Contents/MacOS" "$STAGED_APP/Contents/Resources"
cp "$BUILD_DIR/$APP_NAME" "$STAGED_APP/Contents/MacOS/$APP_NAME"
cp "$PROJECT_DIR/Resources/Info.plist" "$STAGED_APP/Contents/Info.plist"
cp "$PROJECT_DIR/Resources/AppIcon.icns" "$STAGED_APP/Contents/Resources/AppIcon.icns"
cp "$PROJECT_DIR/LICENSE" "$STAGED_APP/Contents/Resources/LICENSE"
codesign --force --sign - "$STAGED_APP"
codesign --verify --strict "$STAGED_APP"
lipo "$STAGED_APP/Contents/MacOS/$APP_NAME" -verify_arch arm64 x86_64

# Keep the previous working product until the replacement has passed validation.
if [[ -e "$APP_DIR" ]]; then
    mv "$APP_DIR" "$PREVIOUS_APP"
fi
if ! mv "$STAGED_APP" "$APP_DIR"; then
    if [[ -e "$PREVIOUS_APP" ]]; then
        mv "$PREVIOUS_APP" "$APP_DIR"
    fi
    exit 1
fi
if [[ -e "$PREVIOUS_APP" ]]; then
    swift -e 'import Foundation; try FileManager.default.trashItem(at: URL(fileURLWithPath: CommandLine.arguments[1]), resultingItemURL: nil)' "$PREVIOUS_APP"
fi
rmdir "$STAGING_DIR"

echo "$APP_DIR"
