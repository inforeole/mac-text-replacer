#!/bin/sh
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
PROJECT_DIR=$(dirname "$SCRIPT_DIR")
CONFIGURATION=${CONFIGURATION:-release}
OUTPUT_DIR="$PROJECT_DIR/.build/app"
APP_DIR="$OUTPUT_DIR/Mac Text Replacer.app"

export CLANG_MODULE_CACHE_PATH="$PROJECT_DIR/.build/clang-cache"
export SWIFTPM_MODULECACHE_OVERRIDE="$PROJECT_DIR/.build/swiftpm-cache"

cd "$PROJECT_DIR"
swift build -c "$CONFIGURATION" --arch arm64 --disable-sandbox
BIN_DIR=$(swift build -c "$CONFIGURATION" --arch arm64 --disable-sandbox --show-bin-path)

rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"
install -m 755 "$BIN_DIR/MacTextReplacer" "$APP_DIR/Contents/MacOS/MacTextReplacer"
install -m 644 "$PROJECT_DIR/Resources/Info.plist" "$APP_DIR/Contents/Info.plist"

SIGNING_IDENTITY=${SIGNING_IDENTITY:-}
if [ -z "$SIGNING_IDENTITY" ] && security find-identity -v -p codesigning 2>/dev/null \
    | grep -Fq '"Mac Text Replacer Local Signing"'; then
    SIGNING_IDENTITY='Mac Text Replacer Local Signing'
fi
if [ -z "$SIGNING_IDENTITY" ]; then
    SIGNING_IDENTITY=-
fi

codesign --force --sign "$SIGNING_IDENTITY" --timestamp=none "$APP_DIR"
find "$APP_DIR" -exec touch -h -t 200001010000 {} +
codesign --verify --deep --strict "$APP_DIR"

printf '%s\n' "$APP_DIR"
