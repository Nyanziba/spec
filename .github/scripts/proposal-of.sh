#!/usr/bin/env bash
# Prints the one proposal a pull request adds (`proposals/<slug>.md`), and fails unless there is
# exactly one.
#
#   .github/scripts/proposal-of.sh <pull request>   (reads GH_TOKEN and REPO)
set -euo pipefail

pr="${1:?usage: .github/scripts/proposal-of.sh <pull request>}"
added="$(gh api --paginate "repos/$REPO/pulls/$pr/files" --jq '.[] | select(.status == "added") | .filename' \
  | grep -E '^proposals/[^/]+\.md$' || true)"
if [ "$(printf '%s' "$added" | grep -c .)" != 1 ]; then
  echo "::error::expected exactly one new proposal in #$pr, found: ${added:-none}" >&2
  exit 1
fi
printf '%s\n' "$added"
