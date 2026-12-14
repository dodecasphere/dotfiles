#!/bin/bash
# PostToolUse on the claude-artifacts publish tools: open a newly created artifact.
# Claude's own auto open is off (CLAUDE_CODE_ARTIFACT_AUTO_OPEN=0 in settings env), so this is the only opener.
# Work Mac: the work Chrome profile. Other Macs: the default browser (same as Claude's built in opener).
# Linux and other systems: nothing (no desktop to open on).
# A republish (slug in tool_input) opens nothing, matching the built in behaviour of opening on first publish only.
[ "$(uname)" = Darwin ] || exit 0
input=$(cat)
[ -n "$(jq -r '.tool_input.slug // empty' <<<"$input")" ] && exit 0
url=$(jq -c '.tool_response' <<<"$input" | grep -oE 'https://claude\.ai/[A-Za-z0-9/_-]+' | head -1)
[ -n "$url" ] || exit 0
if [ "$(scutil --get LocalHostName 2>/dev/null)" = "FSW-FVJHNH2LPH" ]; then
  open -na "Google Chrome" --args --profile-directory="Profile 2" "$url"
else
  open "$url"
fi
