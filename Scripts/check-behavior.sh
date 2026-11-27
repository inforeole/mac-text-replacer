#!/bin/sh
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
PROJECT_DIR=$(dirname "$SCRIPT_DIR")
OUTPUT_DIR="$PROJECT_DIR/.build/behavior-check"
EXECUTABLE="$OUTPUT_DIR/check-behavior"

mkdir -p "$OUTPUT_DIR"

swiftc \
    -swift-version 6 \
    "$PROJECT_DIR/Sources/MacTextReplacerCore/Replacement.swift" \
    "$PROJECT_DIR/Sources/MacTextReplacerCore/ShortcutDetector.swift" \
    "$PROJECT_DIR/Sources/MacTextReplacerCore/FieldEligibility.swift" \
    "$PROJECT_DIR/Sources/MacTextReplacerCore/PlistReplacementImporter.swift" \
    "$PROJECT_DIR/Tests/BehaviorCheck.swift" \
    -o "$EXECUTABLE"

"$EXECUTABLE"
