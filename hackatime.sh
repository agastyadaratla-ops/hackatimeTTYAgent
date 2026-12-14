#!/bin/bash
set -euo pipefail

BASE_URL="https://hackatime.hackclub.com"
CFG="$HOME/.wakatime.cfg"


for cmd in curl jq; do
    if ! command -v "$cmd" >/dev/null; then
        echo "Missing $cmd. Install it with brew install $cmd" >&2
        exit 1
    fi
done

if [[ -z "${HACKATIME_API_KEY:-}" && -f "$CFG" ]]; then
    HACKATIME_API_KEY=$(awk -F '=' '/^[[:space:]]*api_key/ { gsub(/[[:space:]]/, "", $2 ); print $2; exit }' "$CFG")
fi

if [[ -z "${HACKATIME_API_KEY:-}" ]]; then
    echo "No API key found. Run the Hackatime setup first." >&2
    exit 1
fi

api() {
    printf 'Authorization: Bearer %s\n' "$HACKATIME_API_KEY" |
         curl -sSf --max-time 10 -H @- "$BASE_URL$1"
}

api /api/hackatime/v1/users/current/statusbar/today | jq .