#!/usr/bin/env bash
# Makes the commits of the checkout in the current directory emela-bot's.
#
#   .github/scripts/bot-git.sh   (reads GH_TOKEN and APP_SLUG)
set -euo pipefail

id="$(gh api "users/${APP_SLUG}%5Bbot%5D" --jq .id)"
git config user.name "${APP_SLUG}[bot]"
git config user.email "${id}+${APP_SLUG}[bot]@users.noreply.github.com"
