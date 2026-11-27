#!/bin/sh
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
PROJECT_DIR=$(dirname "$SCRIPT_DIR")
SOURCE_APP="$PROJECT_DIR/.build/app/Mac Text Replacer.app"
INSTALL_DIR="$HOME/Applications"
TARGET_APP="$INSTALL_DIR/Mac Text Replacer.app"

"$SCRIPT_DIR/build-app.sh"
mkdir -p "$INSTALL_DIR"

if [ -e "$TARGET_APP" ]; then
    printf '%s\n' "L’installation existante est conservée : $TARGET_APP" >&2
    printf '%s\n' "Déplacez-la ou supprimez-la volontairement avant de relancer ce script." >&2
    exit 1
fi

ditto "$SOURCE_APP" "$TARGET_APP"
printf '%s\n' "Mac Text Replacer a été installé dans $TARGET_APP"
