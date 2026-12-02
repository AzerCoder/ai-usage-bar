#!/bin/bash
# Re-render the screenshots in design/ with sample numbers (never your own accounts).
# Uses a throwaway config + quotaFile, so nothing is fetched and your real config and cache are untouched.
set -euo pipefail
cd "$(dirname "$0")/.."
./build.sh >/dev/null

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
now=$(date +%s)
h=3600; d=86400

cat > "$tmp/quota.json" <<EOF
{
  "ts": $now,
  "claude": {
    "work":     { "five_hour": {"pct": 42, "resets": $((now + 3*h + 1200))}, "seven_day": {"pct": 76, "resets": $((now + 3*d))} },
    "personal": { "five_hour": {"pct": 12, "resets": $((now + 4*h))},        "seven_day": {"pct": 31, "resets": $((now + 5*d))} }
  },
  "agy": {
    "agy":  { "gemini": { "week": {"remaining": 38, "resets": $((now + 4*d))}, "five": {"remaining": 85, "resets": $((now + 2*h))} },
              "claude": { "week": {"remaining": 55, "resets": $((now + 4*d))}, "five": {"remaining": 90, "resets": $((now + 2*h))} } },
    "agy2": { "gemini": { "week": {"remaining": 9,  "resets": $((now + 2*d))}, "five": {"remaining": 60, "resets": $((now + h))} },
              "claude": { "week": {"remaining": 72, "resets": $((now + 2*d))}, "five": {"remaining": 100, "resets": $((now + h))} } },
    "agy3": { "needs_login": true }
  }
}
EOF

cat > "$tmp/config.json" <<EOF
{
  "refreshMinutes": 5,
  "menuBarAccount": "work",
  "claude": [
    { "name": "work", "configDir": "~/.claude" },
    { "name": "personal", "configDir": "~/.claude-personal" }
  ],
  "agy": [
    { "name": "agy", "enabled": true },
    { "name": "agy2", "enabled": true },
    { "name": "agy3", "enabled": true }
  ],
  "quotaFile": "$tmp/quota.json"
}
EOF

USAGE_BAR_CONFIG="$tmp/config.json" USAGE_BAR_CACHE="$tmp/cache" build/Usage.app/Contents/MacOS/Usage --snapshot "$tmp/out"
cp "$tmp/out/hero.png" design/hero.png
cp "$tmp/out/dark.png" design/popover-dark.png
cp "$tmp/out/light.png" design/popover-light.png
cp "$tmp/out/details-dark.png" design/details-dark.png
cp "$tmp/out/menubar-dark.png" design/menubar-dark.png
cp "$tmp/out/menubar-light.png" design/menubar-light.png
echo "Updated the screenshots in design/"
