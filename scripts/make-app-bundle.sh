#!/bin/bash

# make-app-bundle.sh
# Assembles Summerwave.app in a temporary directory (or the path given) so the app
# can be launched with `open` — a bare SwiftPM binary has no Info.plist, which
# means no Dock icon, no bundle id and no LSEnvironment.
#
# Usage:
#   scripts/make-app-bundle.sh [--release] [--arch arm64|x86_64] [--version x.y.z]
#                              [--out <dir>] [--env KEY=VALUE]...
#
# The icon comes from Sources/WaveUI/Resources/SummerwaveIcon.png: the same
# 1024×1024 image the Summerwave README uses, converted to .icns here so the
# repository stores one source image rather than a binary blob per size.

set -eu

RED_BOLD='\033[1;31m'
GREEN='\033[32m'
RESET='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(dirname "$SCRIPT_DIR")"
ICON_PNG="$REPO_DIR/Sources/WaveUI/Resources/SummerwaveIcon.png"

CONFIG=debug
OUT_DIR="$REPO_DIR/.build/app"
VERSION=0.2.0
ARCH=""
ENV_ENTRIES=()

while [ "$#" -gt 0 ]; do
    case "$1" in
        --release) CONFIG=release; shift ;;
        --arch) ARCH="$2"; shift 2 ;;
        --version) VERSION="$2"; shift 2 ;;
        --out) OUT_DIR="$2"; shift 2 ;;
        --env)
            key="${2%%=*}"
            value="${2#*=}"
            ENV_ENTRIES+=("<key>${key}</key><string>${value}</string>")
            shift 2
            ;;
        *)
            echo -e "${RED_BOLD}unknown argument: $1${RESET}" >&2
            exit 1
            ;;
    esac
done

if [ ! -f "$ICON_PNG" ]; then
    echo -e "${RED_BOLD}missing icon: $ICON_PNG${RESET}" >&2
    exit 1
fi

ARCH_ARGS=()
case "$ARCH" in
    ""|universal) ;;
    *) ARCH_ARGS=(--arch "$ARCH") ;;
esac
# universal: one binary that runs on both Apple Silicon and Intel. Needed by the
# .pkg we hand to people whose Mac we know nothing about; the dmg stays per-arch
# because it is smaller and the download page asks the user to pick.
if [ "$ARCH" = "universal" ]; then
    ARCH_ARGS=(--arch arm64 --arch x86_64)
fi

swift build --package-path "$REPO_DIR" -c "$CONFIG" "${ARCH_ARGS[@]}" >/dev/null
BIN="$(swift build --package-path "$REPO_DIR" -c "$CONFIG" "${ARCH_ARGS[@]}" --show-bin-path)/WaveUI"

APP="$OUT_DIR/Summerwave.app"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/waveui-icon.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

# ---- .icns ----
ICONSET="$WORK/AppIcon.iconset"
mkdir -p "$ICONSET"
for size in 16 32 64 128 256 512; do
    sips -z "$size" "$size" "$ICON_PNG" --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
    double=$((size * 2))
    sips -z "$double" "$double" "$ICON_PNG" --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$WORK/AppIcon.icns"

# ---- bundle ----
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Summerwave"
cp "$WORK/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"

# SwiftPM's `Bundle.module` accessor looks in Contents/Resources for the
# generated resource bundle; without it the in-app logo falls back to the
# SF Symbol placeholder.
RESOURCE_BUNDLE="$(dirname "$BIN")/WaveUI_WaveUI.bundle"
if [ -d "$RESOURCE_BUNDLE" ]; then
    cp -R "$RESOURCE_BUNDLE" "$APP/Contents/Resources/"
fi

environment_xml=""
if [ "${#ENV_ENTRIES[@]}" -gt 0 ]; then
    environment_xml="<key>LSEnvironment</key><dict>"
    for entry in "${ENV_ENTRIES[@]}"; do
        environment_xml="$environment_xml$entry"
    done
    environment_xml="$environment_xml</dict>"
fi

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Summerwave</string>
  <key>CFBundleDisplayName</key><string>Summerwave</string>
  <key>CFBundleIdentifier</key><string>org.summerwave.WaveUI</string>
  <key>CFBundleExecutable</key><string>Summerwave</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>26.0</string>
  <key>NSPrincipalClass</key><string>NSApplication</string>
  <key>NSHumanReadableCopyright</key><string>Copyright © 2026 SummerwaveOrg. AGPL-3.0.</string>
  ${environment_xml}
</dict>
</plist>
PLIST

echo -e "${GREEN}🌊 Built $APP${RESET}"
