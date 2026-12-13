#!/usr/bin/env bash
# Posts one event of a proposal to Discord (secret `DISCORD_PROPOSAL_WEBHOOK`, read from WEBHOOK).
# Without the webhook it posts nothing.
#
#   .github/scripts/discord.sh <title> <url> <description> <color> <slug> <pull request>
#
# Every value enters the payload only as a JSON string, and `allowed_mentions` keeps whatever a
# proposal says from pinging anyone.
set -euo pipefail

if [ -z "${WEBHOOK:-}" ]; then
  echo "no DISCORD_PROPOSAL_WEBHOOK; nothing posted"
  exit 0
fi

title="$1" url="$2" description="$3" color="$4" slug="$5" pr="$6"
if [ "${#description}" -gt 1000 ]; then description="${description:0:999}…"; fi
jq -n --arg title "$title" --arg url "$url" --arg description "$description" \
      --argjson color "$color" --arg slug "$slug" --arg pr "$pr" '{
  allowed_mentions: {parse: []},
  embeds: [{
    title: $title[0:256],
    url: $url,
    description: $description,
    color: $color,
    fields: [
      {name: "Proposal", value: ("`" + $slug + "`"), inline: true},
      {name: "Pull request", value: $pr, inline: true}
    ]
  }]
}' | curl -fsS -X POST -H 'Content-Type: application/json' --data @- "$WEBHOOK"
