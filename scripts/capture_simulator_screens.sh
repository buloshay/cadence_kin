#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CAP_DIR="$ROOT_DIR/.gauntlet/captures"
mkdir -p "$CAP_DIR"

IPHONE_UDID="${CADENCE_IPHONE_UDID:-C59F4103-8676-44A3-8E7C-A24E962449EC}"
IPAD_UDID="${CADENCE_IPAD_UDID:-6471C963-F76E-4B58-BB09-5EAB150EA9C8}"
BUNDLE_ID="com.cadencekin.app"
SETTLE_SECONDS="${CADENCE_CAPTURE_SETTLE:-2.8}"

override_status_bar() {
  local udid="$1"
  xcrun simctl status_bar "$udid" override \
    --time "9:41" \
    --dataNetwork wifi \
    --wifiMode active \
    --wifiBars 3 \
    --cellularMode active \
    --cellularBars 4 \
    --batteryState charged \
    --batteryLevel 100 >/dev/null 2>&1 || true
}

capture_route() {
  local udid="$1"
  local route="$2"
  local filename="$3"
  local out_path="$CAP_DIR/$filename"

  xcrun simctl terminate "$udid" "$BUNDLE_ID" >/dev/null 2>&1 || true
  sleep 0.25
  SIMCTL_CHILD_CADENCE_CAPTURE_ROUTE="$route" \
    xcrun simctl launch --terminate-running-process "$udid" "$BUNDLE_ID" \
    "--capture-route=$route"
  sleep "$SETTLE_SECONDS"
  xcrun simctl io "$udid" screenshot "$out_path" >/dev/null
  echo "[captured] $filename (route=$route, device=$udid)"
}

override_status_bar "$IPHONE_UDID"
override_status_bar "$IPAD_UDID"

IPHONE_PAIRS=(
  "awakening:cold_start_awakening.png"
  "guided_trial:guided_trial_combat.png"
  "sanctuary_dark:sanctuary_dark.png"
  "sanctuary_light:sanctuary_light.png"
  "sanctuary_evolution_relics:sanctuary_evolution_relics.png"
  "campaign_atlas_dark:campaign_atlas_dark.png"
  "live_combat_arena:live_combat_arena.png"
  "boss_phase_action:boss_phase_action.png"
  "encore_and_codex:encore_and_codex.png"
  "vault_store_settings:vault_store_settings.png"
)

IPAD_PAIRS=(
  "sanctuary_dark:ipad_sanctuary_dark.png"
  "campaign_atlas_dark:ipad_campaign_atlas.png"
  "live_combat_arena:ipad_combat_arena.png"
)

FILTER="${1:-all}"

for entry in "${IPHONE_PAIRS[@]}"; do
  route="${entry%%:*}"
  file="${entry##*:}"
  if [[ "$FILTER" == "all" || "$FILTER" == "iphone" || "$FILTER" == "$file" || "$FILTER" == "$route" ]]; then
    capture_route "$IPHONE_UDID" "$route" "$file"
  fi
done

for entry in "${IPAD_PAIRS[@]}"; do
  route="${entry%%:*}"
  file="${entry##*:}"
  if [[ "$FILTER" == "all" || "$FILTER" == "ipad" || "$FILTER" == "$file" || "$FILTER" == "$route" ]]; then
    capture_route "$IPAD_UDID" "$route" "$file"
  fi
done

echo "CAPTURE_COMPLETE"
