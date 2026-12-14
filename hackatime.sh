#!/bin/bash
set -euo pipefail

BASE_URL="https://hackatime.hackclub.com"
CFG="$HOME/.wakatime.cfg"
DAILY_GOAL_MIN="${DAILY_GOAL_MIN:-60}"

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

box_title(){
    echo "+----------------------------------+"
    printf "|  %-32.32s|\n" "$1"
    echo "+----------------------------------+"
    echo
}

pause() {
    echo
    read -rp "  Press Enter to go back back..."
}

draw_bar() {
    local elapsed=$1 total=$2 fill=${3:-#}
    local width=30
    local filled=$((elapsed * width / total))
    local empty=$(( width - filled))
    local percent=$(( elapsed *100 / total ))

    printf "["
    printf '%*s' "$filled" "" | tr ' ' "$fill"
    printf '%*s' "$empty" "" | tr ' ' '_'
    printf "] %3d%%\n" "$percent"

}

show_today() {
    local json text seconds minutes
    clear
    box_title "TODAY"

    if ! json=$(api /api/hackatime/v1/users/current/statusbar/today); then
        echo "  Couldn't reach Hackatime. Check your internet connection."
        pause
        return
    fi

    text=$(jq -r '.data.grand_total.text // "0m"' <<< "$json")
    seconds=$(jq -r '(.data.grand_total.total_seconds // 0) | floor' <<< "$json")
    minutes=$(( seconds / 60))

    printf " Coded today: %s\n\n" "$text"
    printf " Daily goal:   "
    if (( minutes >= DAILY_GOAL_MIN)); then
        draw_bar "$DAILY_GOAL_MIN" "$DAILY_GOAL_MIN"
        printf "  Goal reached! Great job!\n"
    else
        draw_bar "$minutes" "$DAILY_GOAL_MIN"
        printf " (%d left)\n" $(( DAILY_GOAL_MIN - minutes ))
    fi

    pause
}