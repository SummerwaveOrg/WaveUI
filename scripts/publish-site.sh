#!/bin/bash

# publish-site.sh
# Publishes site/ to the gh-pages branch, which is what GitHub Pages serves at
# ui.summerwave.org. The branch holds the site *contents* at its root, so it is
# rebuilt from site/ on every publish rather than merged.

set -eu

GREEN='\033[32m'
RESET='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(dirname "$SCRIPT_DIR")"
SITE_DIR="$REPO_DIR/site"
REMOTE="$(git -C "$REPO_DIR" remote get-url origin)"

[ -f "$SITE_DIR/index.html" ] || { echo "no site/index.html" >&2; exit 1; }

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

cp -R "$SITE_DIR/." "$WORK/"
rm -rf "$WORK/.DS_Store"

cd "$WORK"
git init -q -b gh-pages
git add -A
git -c user.name="$(git -C "$REPO_DIR" config user.name || echo SummerwaveOrg)" \
    -c user.email="$(git -C "$REPO_DIR" config user.email || echo noreply@summerwave.org)" \
    commit -q -m "Publish site/ from $(git -C "$REPO_DIR" rev-parse --short HEAD)"
git push -q --force "$REMOTE" gh-pages

echo -e "${GREEN}🌊 published site/ to gh-pages${RESET}"
