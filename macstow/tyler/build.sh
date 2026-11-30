#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
BUILD_DIR="$SCRIPT_DIR/build"
APP_PATH="$SCRIPT_DIR/build/Tyler.app"
mkdir -p "$BUILD_DIR" "$APP_PATH/Contents/MacOS"

cp "$SCRIPT_DIR/Info.plist" "$APP_PATH/Contents/Info.plist"
swiftc -O \
	-framework AppKit \
	-framework ApplicationServices \
	"$SCRIPT_DIR/tyler.swift" \
	-o "$BUILD_DIR/tyler"

cp "$BUILD_DIR/tyler" "$APP_PATH/Contents/MacOS/Tyler"

printf 'Built %s\n' "$BUILD_DIR/tyler"
printf 'Built %s\n' "$APP_PATH"
