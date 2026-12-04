#!/bin/bash

# make-dmg.sh
# Builds Summerwave.app for one architecture and wraps it in a drag-to-install
# disk image:
#
#   dmg/Summerwave-<version>-<arch>.dmg
#
# Usage:
#   scripts/make-dmg.sh [--version x.y.z] [--arch arm64|amd64] [--all]
#
# Defaults to every supported architecture. The images are ad-hoc signed: this
# project has no Developer ID, so a downloaded copy has to be opened once with
# the context menu (or `xattr -dr com.apple.quarantine`). Not notarized.

set -eu

RED_BOLD='\033[1;31m'
GREEN='\033[32m'
RESET='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(dirname "$SCRIPT_DIR")"
APP_NAME="Summerwave"

VERSION=0.1.0
TARGETS=()
while [ "$#" -gt 0 ]; do
    case "$1" in
        --version) VERSION="$2"; shift 2 ;;
        --arch) TARGETS=("$2"); shift 2 ;;
        --all) TARGETS=(arm64 amd64); shift ;;
        *) echo -e "${RED_BOLD}unknown argument: $1${RESET}" >&2; exit 1 ;;
    esac
done
if [ "${#TARGETS[@]}" -eq 0 ]; then
    TARGETS=(arm64 amd64)
fi

OUT_DIR="$REPO_DIR/dmg"
mkdir -p "$OUT_DIR"

# Geometry of the disk image window, in points.
WINDOW_WIDTH=460
WINDOW_HEIGHT=349
ICON_SIZE=128
TEXT_SIZE=13
ICON_TOP=52
ICON_LEFT=$((WINDOW_WIDTH / 4 - ICON_SIZE / 2))
ICON_RIGHT=$((WINDOW_WIDTH * 3 / 4 - ICON_SIZE / 2))

build_one() {
    local arch="$1"
    local swift_arch
    case "$arch" in
        arm64) swift_arch=arm64 ;;
        amd64) swift_arch=x86_64 ;;
        *) echo -e "${RED_BOLD}unknown arch: $arch${RESET}" >&2; exit 1 ;;
    esac

    echo "==> building $APP_NAME $VERSION ($arch)"
    "$SCRIPT_DIR/make-app-bundle.sh" --release --arch "$swift_arch" \
        --version "$VERSION" --out "$REPO_DIR/.build/dmg-$arch" >/dev/null

    local app="$REPO_DIR/.build/dmg-$arch/$APP_NAME.app"
    [ -d "$app" ] || { echo -e "${RED_BOLD}no app at $app${RESET}" >&2; exit 1; }

    echo "    architectures: $(lipo -archs "$app/Contents/MacOS/$APP_NAME")"

    # Ad-hoc signature: it keeps macOS from treating the bundle as damaged and
    # gives the app a stable identity for the permissions it asks for.
    codesign --force --sign - --timestamp=none "$app" >/dev/null 2>&1 || true
    codesign --verify --strict "$app"

    local stage tmp_dmg dmg mount layout_attempts
    stage="$(mktemp -d)"
    tmp_dmg="$(mktemp -u).dmg"
    dmg="$OUT_DIR/$APP_NAME-$VERSION-$arch.dmg"

    cp -R "$app" "$stage/"
    ln -s /Applications "$stage/Applications"
    rm -f "$dmg"

    hdiutil create -volname "$APP_NAME" -srcfolder "$stage" -ov -format UDRW "$tmp_dmg" >/dev/null
    mount="$(hdiutil attach "$tmp_dmg" -nobrowse -noautoopen | grep -o '/Volumes/.*' | tail -1)"
    [ -n "$mount" ] || { echo -e "${RED_BOLD}could not mount the working image${RESET}" >&2; exit 1; }

    # Finder writes .DS_Store on its own schedule, so the result is checked
    # instead of assumed: a fixed sleep sometimes produced an image with no
    # window layout at all.
    layout_attempts=5
    for (( attempt = 1; attempt <= layout_attempts; attempt++ )); do
        osascript <<APPLESCRIPT >/dev/null 2>&1 || true
tell application "Finder"
  tell disk "$APP_NAME"
    open
    delay 1
    set current view of container window to icon view
    set theViewOptions to icon view options of container window
    set arrangement of theViewOptions to not arranged
    set icon size of theViewOptions to $ICON_SIZE
    set text size of theViewOptions to $TEXT_SIZE
    set shows icon preview of theViewOptions to true
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set bounds of container window to {200, 160, $((200 + WINDOW_WIDTH)), $((160 + WINDOW_HEIGHT))}
    set position of item "$APP_NAME.app" of container window to {$ICON_LEFT, $ICON_TOP}
    set position of item "Applications" of container window to {$ICON_RIGHT, $ICON_TOP}
    update without registering applications
    delay 2
    close
  end tell
end tell
APPLESCRIPT

        sync
        if [ -s "$mount/.DS_Store" ]; then
            break
        fi
        if [ "$attempt" -eq "$layout_attempts" ]; then
            echo "    warning: Finder never recorded the window layout" >&2
        fi
    done

    sleep 2
    hdiutil detach "$mount" >/dev/null
    hdiutil convert "$tmp_dmg" -format UDZO -o "$dmg" >/dev/null

    rm -rf "$stage" "$tmp_dmg"
    echo -e "${GREEN}🌊 $dmg ($(du -h "$dmg" | cut -f1))${RESET}"
}

for target in "${TARGETS[@]}"; do
    build_one "$target"
done
